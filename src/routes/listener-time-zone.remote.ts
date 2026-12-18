import { command, getRequestEvent } from '$app/server';
import { error } from '@sveltejs/kit';

/** Time zones available to the page when a listener visits */
interface Observation {
	/** Browser time zone or request estimate */
	detectedTimeZone: string;
	/** Saved preference rendered on the page, if any */
	knownTimeZone: string | null;
}

/**
 * Check the detected time zone against the authenticated listener's preference
 * @param observation - Detected zone and the preference currently shown
 * @returns The action selected by the database for this visit
 */
export const observeListenerTimeZone = command('unchecked', async (observation: Observation) => {
	const { locals } = getRequestEvent();
	if (!locals.session) error(401);
	if (
		typeof observation?.detectedTimeZone !== 'string' ||
		(observation.knownTimeZone !== null && typeof observation.knownTimeZone !== 'string')
	)
		error(400);

	// PostgreSQL may support a browser alias absent from the server's Intl list
	const { data } = await locals.supabase
		.rpc('observe_listener_time_zone', {
			listener_time_zone: observation.detectedTimeZone,
			// Supabase generates a non-nullable argument even though SQL accepts an explicit null
			known_time_zone: observation.knownTimeZone as string
		})
		.throwOnError();
	return data;
});
