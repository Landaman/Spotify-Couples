<script lang="ts">
	import { ChevronDown } from '@lucide/svelte';
	import { getBrowserTimeZone } from '#lib/browser-time-zone.svelte.js';
	import * as AlertDialog from '#lib/components/ui/alert-dialog/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import * as Command from '#lib/components/ui/command/index.js';
	import * as Popover from '#lib/components/ui/popover/index.js';
	import { Skeleton } from '#lib/components/ui/skeleton/index.js';
	import { defaultListeningTimeZone } from '#lib/time-zone.js';
	import { applyAction, enhance } from '$app/forms';
	import { page } from '$app/state';
	import { tick } from 'svelte';
	import { toast } from 'svelte-sonner';

	/** Data and form feedback for the Listening Time Zone section */
	interface Props {
		/** The saved IANA identifier, if configured */
		savedListeningTimeZone: string | null;
		/** Request estimate for browsers without a usable zone */
		requestTimeZone: string | undefined;
		/** Available IANA identifiers */
		timeZones: string[];
		/** Feedback from the latest settings submission */
		result?: { timeZoneError?: string; timeZoneSaved?: boolean } | null;
	}

	let { savedListeningTimeZone, requestTimeZone, timeZones, result }: Props = $props();
	let timeZoneOpen = $state(false);
	let timeZoneTrigger = $state<HTMLButtonElement | null>(null);
	const browserTimeZone = getBrowserTimeZone();
	const detectedTimeZone = $derived.by(() => {
		const zone = defaultListeningTimeZone(browserTimeZone(), requestTimeZone);
		return zone && timeZones.includes(zone) ? zone : undefined;
	});

	// A manual selection takes precedence when the initialization request completes
	let draftTimeZone = $state<string>();
	const timeZone = $derived(draftTimeZone ?? savedListeningTimeZone ?? detectedTimeZone ?? '');
	const timeZoneLabel = $derived(formatTimeZoneLabel(timeZone));

	/** Return the location portion of an IANA identifier */
	function locationName(identifier: string): string {
		return identifier.slice(identifier.lastIndexOf('/') + 1);
	}

	const zonesByLocation = $derived(Object.groupBy(timeZones, locationName));

	/** Include the region when multiple identifiers share a location name */
	function formatTimeZoneLabel(identifier: string): string {
		const location = locationName(identifier);
		const label = (zonesByLocation[location]?.length ?? 0) > 1 ? identifier : location;
		return label.replaceAll('_', ' ');
	}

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

<section id="time-zone" aria-labelledby="time-zone-heading" class="mt-10 scroll-mt-24">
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

	<form method="post" action="?/saveTimeZone" use:enhance>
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
			<Button type="submit" disabled={!timeZone}>Save</Button>
		</div>
	</form>
</section>
