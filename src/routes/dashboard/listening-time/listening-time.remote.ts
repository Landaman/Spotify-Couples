import { posthog } from '#lib/analytics/analytics.server.js';
import type { CompositeTypes } from '#supabase/schema.js';
import { getRequestEvent, query } from '$app/server';
import { error } from '@sveltejs/kit';
import { TopListensDateRanges } from '../shared';
import { parseViewerTimeZone } from '../viewer-time-zone';

/** Generated composite type for an RPC bucket */
type GeneratedPoint = CompositeTypes<'listening_time_point'>;

/** Bucket fields guaranteed by the generated series and SQL coalescing */
type ListeningTimePoint = {
	[Field in keyof GeneratedPoint]: NonNullable<GeneratedPoint[Field]>;
};

/** Date range and viewer time zone for the chart */
interface ListeningTimeFilters {
	/** Number of days to include, or null for all time */
	rangeDays: number | null;
	/** Viewer time zone used for bucket boundaries */
	timeZone: string;
}

/** Fetch both listeners' estimated durations for a supported dashboard date range */
export const getListeningTime = query('unchecked', async (filters: ListeningTimeFilters) => {
	const { locals } = getRequestEvent();
	if (!locals.session) error(401);
	if (!locals.partner) error(403);
	if (!filters) error(400, 'Missing listening time filters');
	const { rangeDays, timeZone } = filters;
	if (!TopListensDateRanges.some(({ days }) => (days ?? null) === rangeDays)) {
		error(400, 'Invalid listening time range');
	}

	const viewerTimeZone = typeof timeZone === 'string' ? parseViewerTimeZone(timeZone) : undefined;
	if (!viewerTimeZone) error(400, 'Invalid listening time zone');

	await locals.dataRefreshPromise;
	return posthog.withSpan('supabase.rpc.get_listening_time', { kind: 'client' }, async () => {
		const { data } = await locals.supabase
			.rpc('get_listening_time', {
				// The required SQL argument accepts NULL for all time
				range_days: rangeDays as number,
				viewer_time_zone: viewerTimeZone
			})
			.single()
			.throwOnError();
		// Each point has a generated bucket date and both durations are coalesced to zero
		return data as Omit<typeof data, 'buckets'> & { buckets: ListeningTimePoint[] };
	});
});
