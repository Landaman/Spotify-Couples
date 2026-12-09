<script lang="ts">
	import { Clock, Heart } from '@lucide/svelte';
	import PageLayout from '#lib/components/page-layout.svelte';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { Label } from '#lib/components/ui/label/index.js';
	import { enhance } from '$app/forms';
	import type { PageProps } from './$types';
	import PartnerSettings from './partner-settings.svelte';

	let { data, form }: PageProps = $props();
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
		<h2 id="time-zone-heading" class="text-xl font-semibold tracking-tight">Listening time zone</h2>
		<form
			method="post"
			action="?/saveTimeZone"
			use:enhance
			class="mt-4 flex flex-col items-start gap-3"
		>
			<Label for="listener-time-zone">Time zone</Label>
			<p id="time-zone-hint" class="text-sm text-muted-foreground">
				Choose the time zone where you usually listen. Leave it blank to clear your selection.
			</p>
			<Input
				id="listener-time-zone"
				name="timeZone"
				list="listener-time-zones"
				value={form?.timeZone ?? data.listenerTimeZone ?? ''}
				placeholder="America/New_York"
				aria-describedby={form?.timeZoneError ? 'time-zone-hint time-zone-error' : 'time-zone-hint'}
				aria-invalid={form?.timeZoneError ? true : undefined}
			/>
			<datalist id="listener-time-zones">
				{#each data.timeZones as timeZone (timeZone)}
					<option value={timeZone}></option>
				{/each}
			</datalist>
			{#if form?.timeZoneError}
				<p id="time-zone-error" role="alert" class="text-sm text-destructive">
					{form.timeZoneError}
				</p>
			{/if}
			<Button type="submit">Save time zone</Button>
			{#if form?.timeZoneSaved}
				<p role="status" class="text-sm text-muted-foreground">Time zone saved.</p>
			{/if}
		</form>
	</section>
</PageLayout>
