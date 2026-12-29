<script lang="ts">
	import { ChevronDown } from '@lucide/svelte';
	import { getBrowserTimeZone } from '#lib/browser-time-zone.svelte.js';
	import PageLayout from '#lib/components/page-layout.svelte';
	import { buttonVariants } from '#lib/components/ui/button/index.js';
	import * as DropdownMenu from '#lib/components/ui/dropdown-menu/index.js';
	import { goto } from '$app/navigation';
	import { resolve } from '$app/paths';
	import { navigating, page } from '$app/state';
	import { SvelteURLSearchParams } from 'svelte/reactivity';
	import type { PageData } from './$types';
	import AverageListeningDay from './average-listening-day/average-listening-day.svelte';
	import ListeningTime from './listening-time/listening-time.svelte';
	import PairingCompleteDialog from './pairing-complete-dialog.svelte';
	import {
		findTopListensDateRange,
		ShowPartnerSearchParameter,
		TopListensDateRanges
	} from './shared';
	import TopListensCard from './top-listens/top-listens-card.svelte';

	const browserTimeZone = getBrowserTimeZone();

	// Show the dialog based on page state
	let dialogOpen = $state(page.url.searchParams.get(ShowPartnerSearchParameter) == 'true');
	$effect(() => {
		if (!dialogOpen && page.url.searchParams.has(ShowPartnerSearchParameter)) {
			// Make sure that back button doesn't go back to dialog open, that would be annoying...
			const url = new URL(page.url.href);
			url.searchParams.delete(ShowPartnerSearchParameter);
			// The resolve is pointless here
			// eslint-disable-next-line svelte/no-navigation-without-resolve
			goto(url, {
				replace: true
			});
		}
	});

	const {
		data
	}: {
		data: PageData;
	} = $props();
	const {
		session: {
			user: { profile: userProfile }
		},
		partner
	} = $derived(data);

	/** Target of an in-progress dashboard navigation */
	const pendingUrl = $derived(
		navigating.type !== null && !navigating.shallow && navigating.to?.route.id === '/dashboard'
			? navigating.to.url
			: null
	);
	/** URL including a category selected through shallow navigation */
	const dashboardUrl = $derived(page.shallow?.url ?? page.url);
	/** Date range to show in the picker while results load */
	const selectedDateRange = $derived(
		pendingUrl
			? (findTopListensDateRange(pendingUrl.searchParams.get('range')) ?? data.dateRange)
			: data.dateRange
	);
	/**
	 * Change the selected date range while preserving the category
	 * @param days - Number of days from the menu, or an empty string for all time
	 * @returns Completion of the dashboard navigation
	 */
	async function selectDateRange(days: string): Promise<void> {
		const search = new SvelteURLSearchParams((pendingUrl ?? dashboardUrl).search);
		if (days === '') search.delete('range');
		else search.set('range', days);
		await goto(resolve(`/dashboard?${search}`), { reset: false });
	}
</script>

<PairingCompleteDialog user={userProfile} {partner} bind:dialogOpen />
<PageLayout title="Dashboard">
	{#snippet headingActions()}
		<DropdownMenu.Root>
			<DropdownMenu.Trigger
				class={buttonVariants({ variant: 'outline', class: 'min-w-0 shrink' })}
				aria-label={`Dashboard date range: ${selectedDateRange.label}`}
			>
				<span class="truncate">{selectedDateRange.label}</span>
				<ChevronDown class="text-muted-foreground" />
			</DropdownMenu.Trigger>
			<DropdownMenu.Content align="end" class="w-48">
				<DropdownMenu.Group>
					<DropdownMenu.Label>Date Range</DropdownMenu.Label>
					<!-- Radio items require a string value, so All Time uses an empty string -->
					<DropdownMenu.RadioGroup
						aria-label="Date range"
						value={selectedDateRange.days?.toString() ?? ''}
						onValueChange={selectDateRange}
					>
						{#each TopListensDateRanges as range (range.days)}
							<DropdownMenu.RadioItem value={range.days?.toString() ?? ''} closeOnSelect>
								{range.label}
							</DropdownMenu.RadioItem>
						{/each}
					</DropdownMenu.RadioGroup>
				</DropdownMenu.Group>
			</DropdownMenu.Content>
		</DropdownMenu.Root>
	{/snippet}

	<div class="space-y-6">
		<div class="grid gap-6 lg:grid-cols-2">
			<ListeningTime
				rangeDays={data.dateRange.days ?? null}
				browserTimeZone={browserTimeZone() ?? data.estimatedBrowserTimeZone}
				partnerName={partner.name}
			/>
			<AverageListeningDay
				rangeDays={data.dateRange.days ?? null}
				savedTimeZone={data.savedListeningTimeZone}
				partnerName={partner.name}
			/>
		</div>
		<TopListensCard
			{dashboardUrl}
			rangeDays={data.dateRange.days ?? null}
			disabled={pendingUrl !== null}
			partnerName={partner.name}
		/>
	</div>
</PageLayout>
