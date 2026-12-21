<script lang="ts">
	import { Clock, Heart, TriangleAlert } from '@lucide/svelte';
	import PageLayout from '#lib/components/page-layout.svelte';
	import { Button } from '#lib/components/ui/button/index.js';
	import { page } from '$app/state';
	import type { PageProps } from './$types';
	import DeleteAccountSettings from './delete-account-settings.svelte';
	import PartnerSettings from './partner-settings.svelte';
	import TimeZoneSettings from './time-zone-settings.svelte';

	let { data, form }: PageProps = $props();
	const activeSection = $derived(page.url.hash === '#time-zone' ? '#time-zone' : '#partner');
</script>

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
		<Button
			href="#delete-account"
			variant="ghost"
			class="w-full justify-start gap-3"
			onclick={onNavigate}
		>
			<TriangleAlert />Danger Zone
		</Button>
	{/snippet}

	<PartnerSettings partner={data.partner} message={form?.message} id="partner" />
	<TimeZoneSettings
		requestTimeZone={data.requestTimeZone}
		savedListeningTimeZone={data.savedListeningTimeZone}
		supportedTimeZones={data.supportedTimeZones}
		timeZones={data.timeZones}
		result={form}
	/>
	<DeleteAccountSettings />
</PageLayout>
