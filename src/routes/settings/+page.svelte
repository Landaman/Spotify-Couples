<script lang="ts">
	import { ChevronDown, Clock, Heart } from '@lucide/svelte';
	import PageLayout from '#lib/components/page-layout.svelte';
	import { Button } from '#lib/components/ui/button/index.js';
	import * as Command from '#lib/components/ui/command/index.js';
	import * as Popover from '#lib/components/ui/popover/index.js';
	import { enhance } from '$app/forms';
	import { onMount, tick } from 'svelte';
	import { toast } from 'svelte-sonner';
	import type { PageProps } from './$types';
	import PartnerSettings from './partner-settings.svelte';

	let { data, form }: PageProps = $props();
	let mounted = $state(false);
	let timeZoneOpen = $state(false);
	let timeZoneTrigger = $state<HTMLButtonElement | null>(null);
	let timeZone = $derived(data.listenerTimeZone ?? '');
	const timeZoneLabel = $derived(formatTimeZoneLabel(timeZone));
	const timeZoneDescription = $derived(
		form?.timeZoneError ? 'time-zone-hint time-zone-error' : 'time-zone-hint'
	);

	onMount(() => {
		mounted = true;
	});

	/** Returns the display label for an IANA identifier without changing the stored value */
	function formatTimeZoneLabel(identifier: string): string {
		return identifier.replaceAll('_', ' ');
	}

	/** Sets the draft time zone and returns focus to the picker */
	async function selectTimeZone(value: string) {
		timeZone = value;
		timeZoneOpen = false;
		await tick();
		timeZoneTrigger?.focus();
	}

	$effect(() => {
		if (form?.timeZoneSaved) toast.success('Time zone saved');
	});
</script>

<PageLayout title="Settings" description="A little housekeeping for your shared listening">
	{#snippet navigation(onNavigate?: () => void)}
		<Button
			href="#partner"
			variant="secondary"
			class="w-full justify-start gap-3"
			aria-current="location"
			onclick={onNavigate}
		>
			<Heart />Partner
		</Button>
		<Button
			href="#time-zone"
			variant="secondary"
			class="w-full justify-start gap-3"
			onclick={onNavigate}
		>
			<Clock />Listening time zone
		</Button>
	{/snippet}

	<PartnerSettings partner={data.partner} message={form?.message} id="partner" />

	<section id="time-zone" aria-labelledby="time-zone-heading" class="mt-10 scroll-mt-24">
		<div class="mb-6">
			<h2 id="time-zone-heading" class="text-xl font-semibold tracking-tight">
				Listening time zone
			</h2>
			<p id="time-zone-hint" class="mt-2 text-sm text-muted-foreground">
				Choose the time zone where you usually listen.
			</p>
		</div>
		<form method="post" action="?/saveTimeZone" use:enhance>
			<div class="flex max-w-88 items-center gap-2">
				{#if mounted}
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
									aria-describedby={timeZoneDescription}
									aria-invalid={form?.timeZoneError ? true : undefined}
									title={timeZoneLabel || undefined}
								>
									<span id="listener-time-zone-value" class="truncate">
										{timeZoneLabel || 'Select a time zone'}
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
										{#each data.timeZones as option (option)}
											{@const label = formatTimeZoneLabel(option)}
											<Command.Item
												value={label}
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
				{:else}
					<select
						required
						name="timeZone"
						class="h-9 min-w-0 flex-1 rounded-md border border-input bg-background px-2 text-sm"
						value={timeZone}
						aria-labelledby="time-zone-heading"
						aria-describedby={timeZoneDescription}
						aria-invalid={form?.timeZoneError ? true : undefined}
					>
						<option value="" disabled>Select a time zone</option>
						{#if timeZone && !data.timeZones.includes(timeZone)}
							<option value={timeZone}>{timeZoneLabel}</option>
						{/if}
						{#each data.timeZones as option (option)}
							<option value={option}>{formatTimeZoneLabel(option)}</option>
						{/each}
					</select>
				{/if}
				<Button type="submit" disabled={mounted && !timeZone}>Save</Button>
			</div>
			{#if form?.timeZoneError}
				<p id="time-zone-error" role="alert" class="mt-2 text-sm text-destructive">
					{form.timeZoneError}
				</p>
			{/if}
		</form>
	</section>
</PageLayout>
