import { posthog } from '#lib/analytics/analytics.server.js';
import { redirectToSignIn } from '#lib/auth/auth.server.js';
import {
	InvalidPartnerException,
	NoPartnerException,
	unpairPartner
} from '#lib/database/pairings.server.js';
import { fail } from '@sveltejs/kit';
import type { Actions, PageServerLoad } from './$types';

/** Suggested time zones shared by server rendering and the browser */
const timeZones = ['UTC', ...Intl.supportedValuesOf('timeZone')];

/** Requires sign-in and loads the current partner and listener time zone */
export const load: PageServerLoad = async (event) => {
	if (!event.locals.session) {
		throw await redirectToSignIn(event.url.pathname, event);
	}

	const { data: listenerTimeZone, error } =
		await event.locals.supabase.rpc('get_listener_time_zone');
	if (error) throw error;

	return { partner: event.locals.partner, listenerTimeZone, timeZones };
};

export const actions = {
	/**
	 * Saves the signed-in listener's submitted time zone. A blank field clears it.
	 * Returns a field error for invalid input and propagates unexpected database errors.
	 */
	saveTimeZone: async ({ locals, request }) => {
		if (!locals.session) return fail(401);

		const value = (await request.formData()).get('timeZone');
		if (typeof value !== 'string') {
			return fail(400, {
				timeZone: undefined,
				timeZoneError: 'Submit a time zone or leave the field blank.'
			});
		}

		const timeZone = value.trim();
		const { error } = await locals.supabase.rpc(
			'set_listener_time_zone',
			timeZone ? { listener_time_zone: timeZone } : {}
		);
		if (error?.code === '22023') {
			return fail(400, {
				timeZone,
				timeZoneError: 'Enter an IANA time zone such as America/New_York or UTC.'
			});
		}
		if (error) throw error;

		return { timeZoneSaved: true };
	},
	/**
	 * Unpairs the authenticated user and refreshes their cached partner.
	 * Returns form errors for invalid requests and expected pairing conflicts;
	 * unexpected errors propagate to SvelteKit's normal error handling.
	 */
	unpair: async ({ locals, request }) => {
		if (!locals.session) {
			return fail(401);
		}

		const partnerId = (await request.formData()).get('partnerId');
		if (typeof partnerId !== 'string') {
			return fail(400);
		}

		try {
			await unpairPartner(locals.supabase, partnerId);
			await locals.refreshPartner();

			posthog.capture({ event: 'partner_unpaired' });
		} catch (error) {
			if (error instanceof NoPartnerException) {
				return fail(409, {
					message: 'You no longer have a partner. Refresh the page and try again.'
				});
			}
			if (error instanceof InvalidPartnerException) {
				return fail(409, { message: 'Your partner has changed. Refresh the page and try again.' });
			}

			throw error;
		}
	}
} satisfies Actions;
