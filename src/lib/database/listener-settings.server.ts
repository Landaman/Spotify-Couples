import { posthog } from '#lib/analytics/analytics.server.js';
import type { Database } from '#supabase/schema.js';
import { PostgrestError, type SupabaseClient } from '@supabase/supabase-js';

/** Raised when the submitted listening time zone is unsupported */
export class InvalidTimeZoneException extends PostgrestError {
	/** Exception name expected from PostgREST */
	static name = 'InvalidTimeZoneException';
	/** SQLSTATE for an invalid parameter value */
	static errorCode = '22023';
}

/**
 * Saves the authenticated listener's time zone
 * @param supabase - Client identifying the listener whose setting should be saved
 * @param timeZone - IANA identifier to save
 * @throws {InvalidTimeZoneException} If the database rejects the time zone
 * @throws {PostgrestError} If an unexpected database error occurs
 */
export async function setListenerTimeZone(supabase: SupabaseClient<Database>, timeZone: string) {
	await posthog.withSpan('supabase.rpc.set_listener_time_zone', { kind: 'client' }, async () => {
		const { error } = await supabase.rpc('set_listener_time_zone', {
			listener_time_zone: timeZone
		});

		if (
			error &&
			error.code === InvalidTimeZoneException.errorCode &&
			error.message === InvalidTimeZoneException.name
		) {
			throw new InvalidTimeZoneException(error);
		} else if (error) {
			throw error;
		}
	});
}
