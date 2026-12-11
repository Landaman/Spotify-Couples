import { parseTimeZone } from '#lib/time-zone.js';
import { command, getRequestEvent } from '$app/server';
import { error } from '@sveltejs/kit';

/**
 * Initializes the signed-in listener's time zone from the browser or request estimate
 * @param browserTimeZone - Browser-reported IANA identifier, if available
 * @returns Whether the saved time zone was initialized
 */
export const initializeListenerTimeZone = command(
	'unchecked',
	async (browserTimeZone: string | undefined) => {
		const { locals, request } = getRequestEvent();
		if (!locals.session) error(401);

		const timeZone =
			parseTimeZone(typeof browserTimeZone === 'string' ? browserTimeZone : undefined) ??
			parseTimeZone(request.headers.get('x-vercel-ip-timezone'));
		if (!timeZone) return false;

		const { data } = await locals.supabase
			.rpc('initialize_listener_time_zone', { listener_time_zone: timeZone })
			.throwOnError();
		return data;
	}
);
