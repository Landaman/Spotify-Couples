import { redirectToSignIn } from '#lib/auth/auth.server.js';
import { parseTimeZone } from '#lib/time-zone.js';
import { redirect } from '@sveltejs/kit';
import { BrowserTimeZoneCookie } from '../shared';
import type { PageServerLoad } from './$types';
import { findTopListensDateRange } from './shared';

export const load: PageServerLoad = async (event) => {
	const {
		locals: { partner, session },
		cookies,
		request,
		url
	} = event;

	// Validate we have a user
	if (!session) {
		throw await redirectToSignIn(url.pathname, event); // If not, sign them in and then come back
	}

	// Validate the user has a partner
	if (!partner) {
		throw redirect(303, '/signup'); // If the user doesn't have a partner, redirect to signup to get them a partner
	}

	const dateRange = findTopListensDateRange(url.searchParams.get('range'));
	if (!dateRange || url.searchParams.has('listener')) {
		const canonical = new URL(url.href);
		canonical.searchParams.delete('listener');
		if (!dateRange) canonical.searchParams.delete('range');
		redirect(303, canonical);
	}

	return {
		dateRange,
		session,
		partner,
		estimatedBrowserTimeZone:
			parseTimeZone(cookies.get(BrowserTimeZoneCookie)) ??
			parseTimeZone(request.headers.get('x-vercel-ip-timezone')) ??
			'UTC'
	};
};
