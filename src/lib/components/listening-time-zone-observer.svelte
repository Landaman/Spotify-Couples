<script lang="ts">
	import { captureException } from '#lib/analytics/analytics.shared.js';
	import { getBrowserTimeZone } from '#lib/browser-time-zone.svelte.js';
	import { Button, buttonVariants } from '#lib/components/ui/button/index.js';
	import * as Dialog from '#lib/components/ui/dialog/index.js';
	import { defaultListeningTimeZone, formatTimeZoneLabel } from '#lib/time-zone.js';
	import { invalidate } from '$app/navigation';
	import { resolve } from '$app/paths';
	import { getAbortSignal, untrack } from 'svelte';
	import { toast } from 'svelte-sonner';
	import { observeListenerTimeZone } from '../../routes/listener-time-zone.remote';
	import { SuggestTimeZoneSearchParameter } from '../../routes/settings/shared';
	import { SavedListeningTimeZoneDependency } from '../../routes/shared';

	/** Inputs for the current listener's visit */
	interface Props {
		/** Signed-in listener, if any */
		listenerId: string | undefined;
		/** Preference already stored for this listener */
		savedListeningTimeZone: string | null;
		/** Validated estimate when browser detection fails */
		requestTimeZone: string | undefined;
	}

	const { listenerId, savedListeningTimeZone, requestTimeZone }: Props = $props();
	const timeZoneSettingsUrl = resolve(`/settings?${SuggestTimeZoneSearchParameter}=true#time-zone`);
	let suggestion = $state<string>();
	const browserTimeZone = getBrowserTimeZone();

	$effect(() => {
		suggestion = undefined;
		if (!listenerId) return;
		const knownTimeZone = savedListeningTimeZone;
		const timeZone = defaultListeningTimeZone(browserTimeZone(), requestTimeZone);
		if (!timeZone) return;

		const signal = getAbortSignal();
		// The command updates its own pending count, which must not retrigger this effect
		void untrack(() => observeListenerTimeZone({ detectedTimeZone: timeZone, knownTimeZone }))
			.then(async (outcome) => {
				if (signal.aborted) return;
				switch (outcome) {
					case 'refresh':
						await invalidate(SavedListeningTimeZoneDependency);
						return;
					case 'suggest':
						suggestion = timeZone;
						return;
					case 'unsupported':
						toast.error('Unsupported Listening Time Zone', {
							description: 'Choose another time zone in Settings.'
						});
						return;
					case 'unchanged':
						return;
				}
			})
			.catch((error: unknown) => {
				if (signal.aborted) return;
				console.error('Could not check listening time zone', error);
				void captureException(error);
				if (knownTimeZone) return;
				toast.error('Listening Time Zone Unconfirmed', {
					description: 'Check your time zone in Settings.'
				});
			});
	});
</script>

<Dialog.Root
	open={!!suggestion}
	onOpenChange={(open) => {
		if (!open) suggestion = undefined;
	}}
>
	<Dialog.Content>
		<Dialog.Header>
			<Dialog.Title>Update Your Listening Time Zone?</Dialog.Title>
			<Dialog.Description>
				For at least a month, your visits have been in {suggestion &&
					formatTimeZoneLabel(suggestion)}. If you’ve moved, update your time zone in
				<Button
					variant="link"
					href={timeZoneSettingsUrl}
					class="inline h-auto border-0 p-0"
					onclick={() => (suggestion = undefined)}
				>
					Settings
				</Button> so your listening charts reflect your local time.
			</Dialog.Description>
		</Dialog.Header>
		<Dialog.Footer>
			<Dialog.Close class={buttonVariants({ variant: 'outline' })}>
				Keep current time zone
			</Dialog.Close>
			<Button href={timeZoneSettingsUrl} onclick={() => (suggestion = undefined)}>
				Open Settings
			</Button>
		</Dialog.Footer>
	</Dialog.Content>
</Dialog.Root>
