<script lang="ts">
	import { Clock, Heart } from '@lucide/svelte';
	import PageLayout from '#lib/components/page-layout.svelte';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { enhance } from '$app/forms';
	import { toast } from 'svelte-sonner';
	import type { PageProps } from './$types';
	import PartnerSettings from './partner-settings.svelte';

	let { data, form }: PageProps = $props();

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
				Choose the time zone where you usually listen. Leave it blank to clear your selection.
			</p>
		</div>
		<form method="post" action="?/saveTimeZone" use:enhance>
			<div class="flex max-w-sm items-center gap-2">
				<Input
					id="listener-time-zone"
					name="timeZone"
					list="listener-time-zones"
					value={form?.timeZone ?? data.listenerTimeZone ?? ''}
					placeholder="America/New_York"
					aria-labelledby="time-zone-heading"
					aria-describedby={form?.timeZoneError
						? 'time-zone-hint time-zone-error'
						: 'time-zone-hint'}
					aria-invalid={form?.timeZoneError ? true : undefined}
				/>
				<Button type="submit">Save</Button>
			</div>
			<datalist id="listener-time-zones">
				{#each data.timeZones as timeZone (timeZone)}
					<option value={timeZone}></option>
				{/each}
			</datalist>
			{#if form?.timeZoneError}
				<p id="time-zone-error" role="alert" class="mt-2 text-sm text-destructive">
					{form.timeZoneError}
				</p>
			{/if}
		</form>
	</section>
</PageLayout>
