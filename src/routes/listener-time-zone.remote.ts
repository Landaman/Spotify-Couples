import { parseTimeZone } from '#lib/time-zone.js';
import { command, getRequestEvent } from '$app/server';
import { error } from '@sveltejs/kit';

/**
 * Checks the signed-in listener's time zone from the browser or request estimate
 * @param browserTimeZone - Browser-reported IANA identifier, if available
 * @returns Whether to refresh settings and which time zone to suggest, if any
 */
export const observeListenerTimeZone = command(
	'unchecked',
	async (browserTimeZone: string | undefined) => {
		const { locals, request } = getRequestEvent();
		if (!locals.session) error(401);

		const timeZone =
			parseTimeZone(typeof browserTimeZone === 'string' ? browserTimeZone : undefined) ??
			parseTimeZone(request.headers.get('x-vercel-ip-timezone'));
		if (!timeZone) return;

		const { data } = await locals.supabase
			.rpc('observe_listener_time_zone', { listener_time_zone: timeZone })
			.throwOnError();
		return {
			initialized: data === 'initialized',
			suggestion: data === 'suggest' ? timeZone : undefined
		};
	}
);
