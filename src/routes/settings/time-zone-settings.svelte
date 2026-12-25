<script lang="ts">
	import { ChevronDown } from '@lucide/svelte';
	import { getBrowserTimeZone } from '#lib/browser-time-zone.svelte.js';
	import * as AlertDialog from '#lib/components/ui/alert-dialog/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import * as Command from '#lib/components/ui/command/index.js';
	import * as Popover from '#lib/components/ui/popover/index.js';
	import { Skeleton } from '#lib/components/ui/skeleton/index.js';
	import * as Tooltip from '#lib/components/ui/tooltip/index.js';
	import { defaultListeningTimeZone, formatTimeZoneLabel } from '#lib/time-zone.js';
	import { applyAction, enhance } from '$app/forms';
	import { goto } from '$app/navigation';
	import { resolve } from '$app/paths';
	import { page } from '$app/state';
	import { tick } from 'svelte';
	import { toast } from 'svelte-sonner';
	import { SuggestTimeZoneSearchParameter } from './shared';

	/** Data and form feedback for the Listening Time Zone section */
	interface Props {
		/** The saved IANA identifier, if configured */
		savedListeningTimeZone: string | null;
		/** Request estimate for browsers without a usable zone */
		requestTimeZone: string | undefined;
		/** All identifiers accepted by the database, including browser aliases */
		supportedTimeZones: ReadonlySet<string>;
		/** Curated choices available in the picker */
		timeZones: string[];
		/** Feedback from the latest settings submission */
		result?: { timeZoneError?: string; timeZoneSaved?: boolean } | null;
	}

	let { savedListeningTimeZone, requestTimeZone, supportedTimeZones, timeZones, result }: Props =
		$props();
	let timeZoneOpen = $state(false);
	let timeZoneTrigger = $state<HTMLButtonElement | null>(null);
	const browserTimeZone = getBrowserTimeZone();
	const detectedTimeZone = $derived.by(() => {
		const zone = defaultListeningTimeZone(browserTimeZone(), requestTimeZone);
		return zone && supportedTimeZones.has(zone) ? zone : undefined;
	});

	// A manual selection takes precedence when the initialization request completes
	let draftTimeZone = $state<string>();
	const timeZone = $derived(draftTimeZone ?? savedListeningTimeZone ?? detectedTimeZone ?? '');
	let saving = $state(false);
	const disabledReason = $derived(
		saving
			? 'Saving your time zone…'
			: !timeZone
				? 'Select a time zone first'
				: timeZone === savedListeningTimeZone
					? 'This time zone is already saved'
					: undefined
	);
	const timeZoneLabel = $derived(formatTimeZoneLabel(timeZone));

	$effect(() => {
		if (page.url.searchParams.get(SuggestTimeZoneSearchParameter) !== 'true') return;
		if (browserTimeZone() === undefined) return;

		// Consume the suggestion once so edits survive and reloads show the saved preference
		if (detectedTimeZone) draftTimeZone = detectedTimeZone;
		void goto(resolve('/settings#time-zone'), {
			replace: true,
			reset: false
		});
	});

	/** Sets the draft time zone and returns focus to the picker */
	async function selectTimeZone(value: string) {
		draftTimeZone = value;
		timeZoneOpen = false;
		await tick();
		timeZoneTrigger?.focus();
	}

	$effect(() => {
		if (result?.timeZoneSaved) toast.success('Time Zone Saved');
	});
</script>

<section id="time-zone" aria-labelledby="time-zone-heading">
	<div class="mb-6">
		<h2 id="time-zone-heading" class="text-xl font-semibold tracking-tight">Listening Time Zone</h2>
		<p id="time-zone-hint" class="mt-2 text-sm text-muted-foreground">
			Choose the time zone where you usually listen, so we can show your listening activity in local
			time.
		</p>
	</div>
	<AlertDialog.Root open={!!result?.timeZoneError}>
		<AlertDialog.Content>
			<AlertDialog.Header>
				<AlertDialog.Title>Unable to Save Time Zone</AlertDialog.Title>
				<AlertDialog.Description>{result?.timeZoneError}</AlertDialog.Description>
			</AlertDialog.Header>
			<AlertDialog.Footer>
				<AlertDialog.Action
					onclick={() => applyAction({ type: 'success', status: 200, location: page.url.href })}
				>
					Dismiss
				</AlertDialog.Action>
			</AlertDialog.Footer>
		</AlertDialog.Content>
	</AlertDialog.Root>

	<form
		method="post"
		action="?/saveTimeZone"
		use:enhance={({ cancel }) => {
			if (disabledReason) return cancel();
			saving = true;
			return async ({ update }) => {
				try {
					await update();
				} finally {
					saving = false;
				}
			};
		}}
	>
		<div class="flex max-w-88 items-center gap-2">
			<input type="hidden" name="timeZone" value={timeZone} />
			<Popover.Root bind:open={timeZoneOpen}>
				<Popover.Trigger bind:ref={timeZoneTrigger}>
					{#snippet child({ props })}
						<Button
							{...props}
							type="button"
							variant="outline"
							class="min-w-0 flex-1 justify-between font-normal"
							role="combobox"
							aria-expanded={timeZoneOpen}
							aria-labelledby="time-zone-heading listener-time-zone-value"
							aria-describedby="time-zone-hint"
							aria-invalid={result?.timeZoneError ? true : undefined}
							title={timeZoneLabel || undefined}
						>
							<span id="listener-time-zone-value" class="truncate">
								{#if !timeZone && browserTimeZone() === undefined}
									<Skeleton class="h-4 w-24" />
								{:else}
									{timeZoneLabel || 'Select a time zone'}
								{/if}
							</span>
							<ChevronDown class="text-muted-foreground" />
						</Button>
					{/snippet}
				</Popover.Trigger>
				<Popover.Content
					align="start"
					class="w-(--bits-popover-anchor-width) max-w-(--bits-popover-content-available-width) p-0"
				>
					<Command.Root>
						<Command.Input placeholder="Search time zones…" aria-label="Search time zones" />
						<Command.List>
							<Command.Empty>No time zones found.</Command.Empty>
							<Command.Group>
								{#each timeZones as option (option)}
									{@const label = formatTimeZoneLabel(option)}
									<Command.Item
										value={option}
										keywords={[label]}
										data-checked={timeZone === option}
										onSelect={() => selectTimeZone(option)}
									>
										{label}
									</Command.Item>
								{/each}
							</Command.Group>
						</Command.List>
					</Command.Root>
				</Popover.Content>
			</Popover.Root>
			{#if disabledReason}
				<Tooltip.Provider>
					<Tooltip.Root>
						<Tooltip.Trigger>
							{#snippet child({ props })}
								<!-- svelte-ignore a11y_no_noninteractive_tabindex (Keyboard users need to focus the tooltip because the button is disabled) -->
								<span {...props} tabindex="0" role="group" aria-label={disabledReason}>
									<Button type="submit" disabled>Save</Button>
								</span>
							{/snippet}
						</Tooltip.Trigger>
						<Tooltip.Content>{disabledReason}</Tooltip.Content>
					</Tooltip.Root>
				</Tooltip.Provider>
			{:else}
				<Button type="submit">Save</Button>
			{/if}
		</div>
	</form>
</section>
