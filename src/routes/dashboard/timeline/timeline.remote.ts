import { posthog } from '#lib/analytics/analytics.server.js';
import { getRequestEvent, query } from '$app/server';
import { error } from '@sveltejs/kit';
import { TopListensDateRanges } from '../shared';

/** Exclusive position in the descending timeline */
interface TimelineCursor {
	/** Original PostgreSQL timestamp, preserving sub-millisecond precision */
	time: string;
	/** Stable tie-breaker for simultaneous plays */
	id: string;
}

/** Dashboard selection and the last visible event, if any */
interface TimelineRequest {
	/** Number of days to include, or null for all time */
	rangeDays: number | null;
	/** Null requests the latest page */
	before: TimelineCursor | null;
}

/** Return a page of moments and the position for fetching older events */
export const getTimeline = query('unchecked', async (filters: TimelineRequest) => {
	const { locals } = getRequestEvent();
	if (!locals.session) error(401);
	if (!locals.partner) error(403);
	if (!filters || !TopListensDateRanges.some(({ days }) => (days ?? null) === filters.rangeDays))
		error(400, 'Invalid timeline filters');
	const { before, rangeDays } = filters;
	if (
		before !== null &&
		(typeof before?.time !== 'string' ||
			!Number.isFinite(Date.parse(before.time)) ||
			typeof before.id !== 'string' ||
			!/^[\da-f]{8}-(?:[\da-f]{4}-){3}[\da-f]{12}$/i.test(before.id))
	)
		error(400, 'Invalid timeline cursor');

	await locals.dataRefreshPromise;
	return posthog.withSpan('supabase.rpc.get_timeline', { kind: 'client' }, async () => {
		const { data } = await locals.supabase
			.rpc('get_timeline', {
				// Required SQL arguments accept NULL for All Time and the initial page
				range_days: rangeDays as number,
				before_time: (before?.time ?? null) as string,
				before_id: (before?.id ?? null) as string
			})
			.throwOnError();
		// The RPC includes one lookahead row so a full last page needs no empty follow-up
		const events = data.slice(0, 25);
		const last = events.at(-1);
		return {
			events,
			next:
				last && data.length > events.length ? { time: last.occurred_at, id: last.play_id } : null
		};
	});
});
