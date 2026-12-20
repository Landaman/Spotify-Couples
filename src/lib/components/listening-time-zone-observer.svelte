<script lang="ts">
	import { captureException } from '#lib/analytics/analytics.shared.js';
	import { getBrowserTimeZone } from '#lib/browser-time-zone.svelte.js';
	import { defaultListeningTimeZone } from '#lib/time-zone.js';
	import { invalidate } from '$app/navigation';
	import { getAbortSignal, untrack } from 'svelte';
	import { toast } from 'svelte-sonner';
	import { initializeListenerTimeZone } from '../../routes/listener-time-zone.remote';
	import { SavedListeningTimeZoneDependency } from '../../routes/shared';

	/** Inputs for the current listener's first visit */
	interface Props {
		/** Signed-in listener, if any */
		listenerId: string | undefined;
		/** Preference already stored for this listener */
		savedListeningTimeZone: string | null;
		/** Validated estimate when browser detection fails */
		requestTimeZone: string | undefined;
	}

	const { listenerId, savedListeningTimeZone, requestTimeZone }: Props = $props();
	const browserTimeZone = getBrowserTimeZone();

	$effect(() => {
		if (!listenerId || savedListeningTimeZone) return;
		const timeZone = defaultListeningTimeZone(browserTimeZone(), requestTimeZone);
		if (!timeZone) return;

		const signal = getAbortSignal();
		// The command updates its own pending count, which must not retrigger this effect
		void untrack(() => initializeListenerTimeZone(timeZone))
			.then(async (outcome) => {
				if (signal.aborted) return;
				if (outcome === 'unsupported') {
					toast.error('Unsupported Listening Time Zone', {
						description: 'Choose another time zone in Settings.'
					});
					return;
				}
				// A concurrent manual save may have won. Read back the actual preference.
				await invalidate(SavedListeningTimeZoneDependency);
			})
			.catch((error: unknown) => {
				if (signal.aborted) return;
				console.error('Could not initialize listening time zone', error);
				void captureException(error);
				toast.error('Listening Time Zone Unconfirmed', {
					description: 'Check your time zone in Settings.'
				});
			});
	});
</script>
