import { posthog } from '#lib/analytics/analytics.server.js';
import { redirectToSignIn } from '#lib/auth/auth.server.js';
import {
	InvalidPartnerException,
	NoPartnerException,
	unpairPartner
} from '#lib/database/pairings.server.js';
import { fail, redirect } from '@sveltejs/kit';
import { PlayRefreshCookie } from '../shared';
import type { Actions, PageServerLoad } from './$types';
import { DeleteAccountConfirmation } from './delete-account';

/** Requires sign-in and loads the current partner for the settings page */
export const load: PageServerLoad = async (event) => {
	if (!event.locals.session) {
		throw await redirectToSignIn(event.url.pathname, event);
	}

	return { partner: event.locals.partner, accountId: event.locals.session.user.id };
};

export const actions = {
	/**
	 * Permanently deletes the signed-in account after validating the submitted
	 * account ID and confirmation, then clears the session and redirects home.
	 * Returns an action error if confirmation or deletion fails.
	 */
	deleteAccount: async ({ cookies, locals, request }) => {
		if (!locals.session) {
			return fail(401);
		}

		const form = await request.formData();
		if (form.get('accountId') !== locals.session.user.id) {
			return fail(409, {
				deleteAccountError: 'Your session changed. Refresh the page and try again.'
			});
		}
		const confirmation = form.get('confirmation');
		if (confirmation !== DeleteAccountConfirmation) {
			return fail(400);
		}

		const { error } = await locals.supabase.rpc('delete_account');
		if (error) {
			console.error(error);
			posthog.captureException(error);
			return fail(500);
		}

		await locals.supabase.auth.signOut({ scope: 'local' });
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
