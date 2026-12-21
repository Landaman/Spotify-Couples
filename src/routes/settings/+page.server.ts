import { posthog } from '#lib/analytics/analytics.server.js';
import { redirectToSignIn } from '#lib/auth/auth.server.js';
import {
	InvalidTimeZoneException,
	setListenerTimeZone
} from '#lib/database/listener-settings.server.js';
import {
	InvalidPartnerException,
	NoPartnerException,
	unpairPartner
} from '#lib/database/pairings.server.js';
import { fail, redirect } from '@sveltejs/kit';
import { PlayRefreshCookie, SavedListeningTimeZoneDependency } from '../shared';
import type { Actions, PageServerLoad } from './$types';

// Keep the picker concise while allowing other supported identifiers during detection
const pickerTimeZones = ['UTC', ...Intl.supportedValuesOf('timeZone')];

/** Requires sign-in and loads the current partner and listener time zone */
export const load: PageServerLoad = async (event) => {
	if (!event.locals.session) {
		throw await redirectToSignIn(event.url.pathname, event);
	}

	event.depends(SavedListeningTimeZoneDependency);
	const { data: settings, error } = await event.locals.supabase.rpc('get_listener_settings');
	if (error) throw error;

	const supportedTimeZones = new Set(settings.supported_time_zones);
	return {
		partner: event.locals.partner,
		savedListeningTimeZone: settings.time_zone,
		supportedTimeZones,
		timeZones: pickerTimeZones.filter((zone) => supportedTimeZones.has(zone))
	};
};

export const actions = {
	/**
	 * Saves the signed-in listener's submitted time zone.
	 * Returns a field error for invalid input and propagates unexpected database errors.
	 */
	saveTimeZone: async ({ locals, request }) => {
		if (!locals.session) return fail(401);

		const value = (await request.formData()).get('timeZone');
		const timeZone = typeof value === 'string' ? value.trim() : '';
		if (!timeZone) {
			return fail(400, { timeZoneError: 'Select a time zone.' });
		}

		try {
			await setListenerTimeZone(locals.supabase, timeZone);
		} catch (error) {
			if (error instanceof InvalidTimeZoneException) {
				return fail(400, {
					timeZoneError: 'Enter an IANA time zone such as America/New_York or UTC.'
				});
			}

			throw error;
		}

		return { timeZoneSaved: true };
	},
	/**
	 * Permanently deletes the signed-in account, attempts local sign-out, and redirects home.
	 * Returns an action error if the caller is signed out or deletion fails.
	 */
	deleteAccount: async ({ cookies, locals }) => {
		if (!locals.session) {
			return fail(401);
		}

		const { error } = await locals.supabase.rpc('delete_account');
		if (error) {
			console.error(error);
			posthog.captureException(error);
			return fail(500);
		}

		// Account deletion already revoked the sessions, so report cleanup errors and continue home
		try {
			const { error: signOutError } = await locals.supabase.auth.signOut({ scope: 'local' });
			if (signOutError) throw signOutError;
		} catch (signOutError) {
			console.error('Local sign-out failed after account deletion', signOutError);
			posthog.captureException(signOutError);
		}
		cookies.delete(PlayRefreshCookie, { path: '/' });
		throw redirect(303, '/');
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
