import { posthog } from '#lib/analytics/analytics.server.js';
import type { Database, Tables } from '#supabase/schema.js';
import { getRequestEvent, query } from '$app/server';
import { error } from '@sveltejs/kit';
import { TopListensDateRanges } from '../shared';

/** RPCs that accept the dashboard’s date filter */
type RankingRpc = 'get_top_songs' | 'get_top_artists' | 'get_top_albums' | 'get_top_genres';

/**
 * Validate the date range and fetch both listeners’ rankings for the authenticated couple
 * @param rpc - Category-specific Supabase RPC
 * @param rangeDays - Number of days to include, or null for all time
 * @returns Typed ranking rows
 * @throws An HTTP error for invalid requests or a PostgrestError if the RPC fails
 */
async function loadRanking<Rpc extends RankingRpc>(rpc: Rpc, rangeDays: number | null) {
	const { locals } = getRequestEvent();
	if (!locals.session) error(401);
	if (!locals.partner) error(403);

	if (!TopListensDateRanges.some(({ days }) => (days ?? null) === rangeDays)) {
		error(400, 'Invalid Top Listens date range');
	}

	await locals.dataRefreshPromise;
	return posthog.withSpan(`supabase.rpc.${rpc}`, { kind: 'client' }, async () => {
		const { data } = await locals.supabase
			// The required SQL argument accepts NULL for all time
			.rpc(rpc, { range_days: rangeDays as number })
			.throwOnError();
		return data;
	});
}

/** Positions in each listener’s top five, which the generated types can't mark as nullable */
interface Ranks {
	/** Viewer's rank, or null outside their top five */
	user_rank: number | null;
	/** Partner's rank, or null outside their top five */
	partner_rank: number | null;
}

/** Track metadata selected by the song RPC from the joined Spotify tables */
type RankedTrack = Pick<Tables<'tracks'>, 'id' | 'name'> & {
	/** Album required by the track's foreign key */
	album: Pick<Tables<'albums'>, 'id' | 'name' | 'picture_url'>;
	/** Credited artists in track order, or an empty array */
	artists: Pick<Tables<'artists'>, 'id' | 'name'>[];
};

/** Fetch the highest-ranked songs and their track metadata */
export const getTopSongs = query('unchecked', async (rangeDays: number | null) => {
	const rows = await loadRanking('get_top_songs', rangeDays);
	// Supabase marks every composite attribute nullable. The joins and ARRAY query
	// guarantee these projections of the source tables, including nullable artwork.
	return rows as (Omit<(typeof rows)[number], 'track' | keyof Ranks> &
		Ranks & { track: RankedTrack })[];
});

/** Artist RPC row with the source table's nullable artwork URL */
type ArtistRanking = Omit<
	Database['public']['Functions']['get_top_artists']['Returns'][number],
	'picture_url' | keyof Ranks
> &
	Ranks &
	Pick<Tables<'artists'>, 'picture_url'>;

/** Fetch the highest-ranked artists */
export const getTopArtists = query(
	'unchecked',
	(rangeDays: number | null): Promise<ArtistRanking[]> => loadRanking('get_top_artists', rangeDays)
);

/** Album RPC row with the source table's nullable artwork URL */
type AlbumRanking = Omit<
	Database['public']['Functions']['get_top_albums']['Returns'][number],
	'picture_url' | keyof Ranks
> &
	Ranks &
	Pick<Tables<'albums'>, 'picture_url'>;

/** Fetch the highest-ranked albums */
export const getTopAlbums = query(
	'unchecked',
	(rangeDays: number | null): Promise<AlbumRanking[]> => loadRanking('get_top_albums', rangeDays)
);

/** Genre RPC row */
type GenreRanking = Omit<
	Database['public']['Functions']['get_top_genres']['Returns'][number],
	keyof Ranks
> &
	Ranks;

/** Fetch the highest-ranked genres */
export const getTopGenres = query(
	'unchecked',
	(rangeDays: number | null): Promise<GenreRanking[]> => loadRanking('get_top_genres', rangeDays)
);

/** Live results for both listeners in the selected category */
export type RankingQuery = ReturnType<
	typeof getTopSongs | typeof getTopArtists | typeof getTopAlbums | typeof getTopGenres
>;
