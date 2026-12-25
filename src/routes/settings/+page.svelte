<script lang="ts">
	import { Clock, Heart, TriangleAlert } from '@lucide/svelte';
	import PageLayout from '#lib/components/page-layout.svelte';
	import { Button } from '#lib/components/ui/button/index.js';
	import { onMount } from 'svelte';
	import type { PageProps } from './$types';
	import DeleteAccountSettings from './delete-account-settings.svelte';
	import PartnerSettings from './partner-settings.svelte';
	import TimeZoneSettings from './time-zone-settings.svelte';

	let { data, form }: PageProps = $props();
	const sections = [
		{ id: 'partner', label: 'Partner', icon: Heart },
		{ id: 'time-zone', label: 'Listening Time Zone', icon: Clock },
		{ id: 'delete-account', label: 'Danger Zone', icon: TriangleAlert }
	];
	let activeSection = $state('partner');

	/** Tracks scroll progress because multiple anchors can land at the same scroll position */
	function trackScroll() {
		const scrollRange = document.documentElement.scrollHeight - window.innerHeight;
		if (scrollRange <= 0) return;

		const progress = Math.min(1, Math.max(0, window.scrollY / scrollRange));
		activeSection = sections[Math.round(progress * (sections.length - 1))].id;
	}

	/** Honors direct links even when multiple targets share the last scroll position */
	function trackHash() {
		const target = sections.find(({ id }) => location.hash === '#' + id);
		if (target) activeSection = target.id;
		else trackScroll();
	}

	onMount(trackHash);
</script>

<svelte:window onscroll={trackScroll} onresize={trackScroll} onhashchange={trackHash} />

<PageLayout title="Settings" description="A little housekeeping for your shared listening">
	{#snippet navigation(onNavigate?: () => void)}
		{#each sections as { id, label, icon: Icon } (id)}
			<Button
				href={'#' + id}
				variant={activeSection === id ? 'secondary' : 'ghost'}
				class="w-full justify-start gap-3"
				aria-current={activeSection === id ? 'location' : undefined}
				onclick={() => {
					onNavigate?.();
					requestAnimationFrame(() => (activeSection = id));
				}}
			>
				<Icon />{label}
			</Button>
		{/each}
	{/snippet}

	<div class="flex flex-col gap-20 *:scroll-mt-24">
		<PartnerSettings partner={data.partner} message={form?.message} id="partner" />
		<TimeZoneSettings
			requestTimeZone={data.requestTimeZone}
			savedListeningTimeZone={data.savedListeningTimeZone}
			supportedTimeZones={data.supportedTimeZones}
			timeZones={data.timeZones}
			result={form}
		/>
		<DeleteAccountSettings />
	</div>
</PageLayout>
