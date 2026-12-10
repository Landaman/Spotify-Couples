<script lang="ts">
	import { Clock, Heart } from '@lucide/svelte';
	import PageLayout from '#lib/components/page-layout.svelte';
	import { Button } from '#lib/components/ui/button/index.js';
	import { onMount } from 'svelte';
	import type { PageProps } from './$types';
	import PartnerSettings from './partner-settings.svelte';
	import TimeZoneSettings from './time-zone-settings.svelte';

	let { data, form }: PageProps = $props();
	let activeSection = $state('#partner');

	onMount(updateActiveSection);

	/** Highlights the section named in the URL, defaulting to Partner */
	function updateActiveSection() {
		activeSection = window.location.hash === '#time-zone' ? '#time-zone' : '#partner';
	}
</script>

<svelte:window onhashchange={updateActiveSection} />

<PageLayout title="Settings" description="A little housekeeping for your shared listening">
	{#snippet navigation(onNavigate?: () => void)}
		<Button
			href="#partner"
			variant={activeSection === '#partner' ? 'secondary' : 'ghost'}
			class="w-full justify-start gap-3"
			aria-current={activeSection === '#partner' ? 'location' : undefined}
			onclick={onNavigate}
		>
			<Heart />Partner
		</Button>
		<Button
			href="#time-zone"
			variant={activeSection === '#time-zone' ? 'secondary' : 'ghost'}
			class="w-full justify-start gap-3"
			aria-current={activeSection === '#time-zone' ? 'location' : undefined}
			onclick={onNavigate}
		>
			<Clock />Listening Time Zone
		</Button>
	{/snippet}

	<PartnerSettings partner={data.partner} message={form?.message} id="partner" />

	<TimeZoneSettings
		listenerTimeZone={data.listenerTimeZone}
		timeZones={data.timeZones}
		result={form}
	/>
</PageLayout>
