import { posthog } from '#lib/analytics/analytics.server.js';
import type { Database, Tables } from '#supabase/schema.js';
import { getRequestEvent, query } from '$app/server';
import { error } from '@sveltejs/kit';
import { TopListensDateRanges, TopListensListeners, type RankingFilters } from '../shared';

/** RPCs that accept the dashboard’s listener and date filters */
type RankingRpc = 'get_top_songs' | 'get_top_artists' | 'get_top_albums' | 'get_top_genres';

/**
 * Validate filters and fetch a ranking for the authenticated couple
 * @param rpc - Category-specific Supabase RPC
 * @param filters - Listener and date filters from the client
 * @returns Typed ranking rows
 * @throws An HTTP error for invalid requests or a PostgrestError if the RPC fails
 */
async function loadRanking<Rpc extends RankingRpc>(rpc: Rpc, filters: RankingFilters) {
	const { locals } = getRequestEvent();
	if (!locals.session) error(401);
	if (!locals.partner) error(403);

	if (
		!filters ||
		!TopListensListeners.includes(filters.listener) ||
		!TopListensDateRanges.some(({ days }) => (days ?? null) === filters.rangeDays)
	) {
		error(400, 'Invalid Top Listens filters');
	}

	await locals.dataRefreshPromise;
	return posthog.withSpan(`supabase.rpc.${rpc}`, { kind: 'client' }, async () => {
		const { data } = await locals.supabase
			.rpc(rpc, {
				listener: filters.listener,
				// The required SQL argument accepts NULL for all time
				range_days: filters.rangeDays as number
			})
			.throwOnError();
		return data;
	});
}

/** Track metadata selected by the song RPC from the joined Spotify tables */
type RankedTrack = Pick<Tables<'tracks'>, 'id' | 'name'> & {
	/** Album required by the track's foreign key */
	album: Pick<Tables<'albums'>, 'id' | 'name' | 'picture_url'>;
	/** Credited artists in track order, or an empty array */
	artists: Pick<Tables<'artists'>, 'id' | 'name'>[];
};

/** Fetch the highest-ranked songs and their track metadata */
export const getTopSongs = query('unchecked', async (filters: RankingFilters) => {
	const rows = await loadRanking('get_top_songs', filters);
	// Supabase marks every composite attribute nullable. The joins and ARRAY query
	// guarantee these projections of the source tables, including nullable artwork.
	return rows as (Omit<(typeof rows)[number], 'track'> & { track: RankedTrack })[];
});

/** Artist RPC row with the source table's nullable artwork URL */
type ArtistRanking = Omit<
	Database['public']['Functions']['get_top_artists']['Returns'][number],
	'picture_url'
> &
	Pick<Tables<'artists'>, 'picture_url'>;

/** Fetch the highest-ranked artists */
export const getTopArtists = query(
	'unchecked',
	(filters: RankingFilters): Promise<ArtistRanking[]> => loadRanking('get_top_artists', filters)
);

/** Album RPC row with the source table's nullable artwork URL */
type AlbumRanking = Omit<
	Database['public']['Functions']['get_top_albums']['Returns'][number],
	'picture_url'
> &
	Pick<Tables<'albums'>, 'picture_url'>;

/** Fetch the highest-ranked albums */
export const getTopAlbums = query('unchecked', (filters: RankingFilters): Promise<AlbumRanking[]> =>
	loadRanking('get_top_albums', filters)
);

/** Fetch the highest-ranked genres */
export const getTopGenres = query('unchecked', (filters: RankingFilters) =>
	loadRanking('get_top_genres', filters)
);

/** Live results for one listener in the selected category */
export type RankingQuery = ReturnType<
	typeof getTopSongs | typeof getTopArtists | typeof getTopAlbums | typeof getTopGenres
>;
