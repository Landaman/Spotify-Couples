// See https://kit.svelte.dev/docs/types#app

import type { Profile } from '#lib/database/profiles.js';
import type { Database } from '#supabase/schema.js';
import type { Session, SupabaseClient, User } from '@supabase/supabase-js';
import type { Span } from 'posthog-node';

type UserWithData = User & {
	profile: Profile;
};
type SessionWithUserWithData = Session & {
	user: UserWithData;
};

// for information about these interfaces
declare global {
	namespace App {
		// interface Error {}
		interface Locals {
			/** Saved listening preference, independent of the current browser zone */
			savedListeningTimeZone: string | null;
			/** Request span and replay correlation retained for framework error handling */
			analytics?: {
				/** Root request span used when no operation span remains active */
				span: Span;
				/** Browser replay session associated with this request */
				sessionId?: string;
			};
			/**
			 * The supabase client to use with all SSR
			 */
			supabase: SupabaseClient<Database>;
			/**
			 * The user's current supabase session, if valid.
			 */
			session: SessionWithUserWithData | null;
			/**
			 * The user's current partner profile, if they have one.
			 */
			partner: Profile | null;
			/**
			 * Refreshes the request-local session and partner after an auth mutation.
			 */
			refreshSession: () => Promise<SessionWithUserWithData | null>;
			/**
			 * Refreshes the request-local partner after a partner-only mutation.
			 */
			refreshPartner: () => Promise<Profile | null>;
			/**
			 * Promise that resolves when any necessary data refresh is complete.
			 */
			dataRefreshPromise: Promise<boolean> | undefined;
		}
		interface PageData {
			pageInformation?: {
				/**
				 * Name to add onto the pre-existing site name set in the root layout
				 */
				pageTitle?: string;
				/**
				 * Whether this page needs data before loading. This won't actually affect
				 * anything other than a toast showing while data is being loaded.
				 * Pages should look at dataRefreshPromise to actually determine the loading state
				 */
				needsData?: boolean;
			};
			/**
			 * The supabase client to use with all SSR
			 */
			supabase: SupabaseClient<Database>;
			/**
			 * The user's current supabase session, if valid
			 */
			session: SessionWithUserWithData | null;
			/**
			 * Promise that resolves when any necessary data refresh is complete
			 */
			dataRefreshPromise: Promise<boolean> | undefined;
		}

		// interface PageState {}
		// interface Platform {}
	}
}

// This indicates to the compiler that this is a module, which
// is important to augment global
export {};
