import { InvalidTimeZoneException } from '#lib/database/listener-settings.server.js';
import { command, getRequestEvent } from '$app/server';
import { error } from '@sveltejs/kit';

/** Outcome of trying to save the detected listening time zone */
type InitializationResult = 'initialized' | 'already_configured' | 'unsupported';

/**
 * Initializes the signed-in listener's time zone from the browser or request estimate
 * @param detectedTimeZone - IANA identifier shown in Settings during initialization
 * @returns Whether initialization succeeded, a preference exists, or the zone is unsupported
 */
export const initializeListenerTimeZone = command(
	'unchecked',
	async (detectedTimeZone: string): Promise<InitializationResult> => {
		const { locals } = getRequestEvent();
		if (!locals.session) error(401);

		if (typeof detectedTimeZone !== 'string') return 'unsupported';

		// PostgreSQL may support a browser alias absent from the server's Intl list
		const { data, error: rpcError } = await locals.supabase.rpc('initialize_listener_time_zone', {
			listener_time_zone: detectedTimeZone
		});
		if (rpcError) {
			if (
				rpcError.code === InvalidTimeZoneException.errorCode &&
				rpcError.message === InvalidTimeZoneException.name
			) {
				return 'unsupported';
			}
			throw rpcError;
		}
		return data ? 'initialized' : 'already_configured';
	}
);
