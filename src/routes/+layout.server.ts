import type { LayoutServerLoad } from './$types';

/**
 * Server load, provides the session to all load functions
 */
export const load: LayoutServerLoad = async ({
	locals: { dataRefreshPromise, savedListeningTimeZone, session },
	cookies
}) => {
	return {
		dataRefreshPromise,
		savedListeningTimeZone,
		session,
		cookies: cookies.getAll()
	};
};
