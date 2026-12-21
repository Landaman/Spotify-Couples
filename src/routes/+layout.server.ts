import { parseTimeZone } from '#lib/time-zone.js';
import type { LayoutServerLoad } from './$types';
import { SavedListeningTimeZoneDependency } from './shared';

/**
 * Server load, provides the session to all load functions
 */
export const load: LayoutServerLoad = async ({
	locals: { dataRefreshPromise, savedListeningTimeZone, session },
	cookies,
	depends,
	request
}) => {
	depends(SavedListeningTimeZoneDependency);
	return {
		dataRefreshPromise,
		savedListeningTimeZone,
		requestTimeZone: parseTimeZone(request.headers.get('x-vercel-ip-timezone')),
		session,
		cookies: cookies.getAll()
	};
};
