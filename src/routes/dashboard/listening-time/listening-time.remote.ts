import { posthog } from '#lib/analytics/analytics.server.js';
import { getRequestEvent, query } from '$app/server';
import { error } from '@sveltejs/kit';
import { TopListensDateRanges } from '../shared';

/** Fetch both listeners' estimated durations for a supported dashboard date range */
export const getListeningTime = query('unchecked', async (rangeDays: number | null) => {
	const { locals } = getRequestEvent();
	if (!locals.session) error(401);
	if (!locals.partner) error(403);
	if (!TopListensDateRanges.some(({ days }) => (days ?? null) === rangeDays)) {
		error(400, 'Invalid listening time range');
	}

	await locals.dataRefreshPromise;
	return posthog.withSpan('supabase.rpc.get_listening_time', { kind: 'client' }, async () => {
		const { data } = await locals.supabase
			.rpc('get_listening_time', {
				// The required SQL argument accepts NULL for all time
				range_days: rangeDays as number
			})
			.throwOnError();
		return data;
	});
});
