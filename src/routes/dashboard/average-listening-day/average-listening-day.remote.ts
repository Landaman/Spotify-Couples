import { posthog } from '#lib/analytics/analytics.server.js';
import { getRequestEvent, query } from '$app/server';
import { error } from '@sveltejs/kit';
import { TopListensDateRanges } from '../shared';

/** Estimated listening time for one hour, with null for unconfigured listeners */
interface AverageListeningHour {
	/** Local hour from midnight (0) to 11 p.m. (23) */
	hour_of_day: number;
	/** Requesting listener's average milliseconds in this hour */
	user_average_ms: number | null;
	/** Partner's average milliseconds in this hour */
	partner_average_ms: number | null;
}

/** Date range and saved preference for the chart */
interface AverageListeningDayFilters {
	/** Number of days to include, or null for all time */
	rangeDays: number | null;
	/** Only keys the query. The database reads the saved preference itself */
	savedTimeZone: string | null;
}

/** Fetch the average day for both listeners over the selected date range */
export const getAverageListeningDay = query(
	'unchecked',
	async (filters: AverageListeningDayFilters) => {
		const { locals } = getRequestEvent();
		if (!locals.session) error(401);
		if (!locals.partner) error(403);
		if (!filters) error(400, 'Missing listening time filters');
		const { rangeDays } = filters;
		if (!TopListensDateRanges.some(({ days }) => (days ?? null) === rangeDays)) {
			error(400, 'Invalid listening time range');
		}

		await locals.dataRefreshPromise;
		return posthog.withSpan(
			'supabase.rpc.get_average_listening_day',
			{ kind: 'client' },
			async () => {
				const { data } = await locals.supabase
					.rpc('get_average_listening_day', {
						// The required SQL argument accepts NULL for all time
						range_days: rangeDays as number
					})
					.throwOnError();
				const hours: AverageListeningHour[] = data;
				return hours;
			}
		);
	}
);
