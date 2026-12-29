<script lang="ts">
	import * as Card from '#lib/components/ui/card/index.js';
	import * as Chart from '#lib/components/ui/chart/index.js';
	import { Skeleton } from '#lib/components/ui/skeleton/index.js';
	import { resolve } from '$app/paths';
	import { Text as ChartText, LineChart } from 'layerchart';
	import type { ComponentProps } from 'svelte';
	import { getListeningTimeSeries } from '../listening-time/shared';
	import { getAverageListeningDay } from './average-listening-day.remote';

	/** Dashboard filters and display name for the average day card */
	interface Props {
		/** Number of days to include, or null for all time */
		rangeDays: number | null;
		/** Viewer's saved listening time zone, which refetches the chart when it changes */
		savedTimeZone: string | null;
		/** Name of the other listener */
		partnerName: string;
	}

	const { rangeDays, savedTimeZone, partnerName }: Props = $props();
	const result = $derived(getAverageListeningDay({ rangeDays, savedTimeZone }));
	const series = $derived(getListeningTimeSeries(partnerName));
	const points = $derived(
		(result.current ?? []).map(({ hour_of_day, user_average_ms, partner_average_ms }) => ({
			hour: hour_of_day,
			you: user_average_ms === null ? null : user_average_ms / 60_000,
			partner: partner_average_ms === null ? null : partner_average_ms / 60_000
		}))
	);
	const configuredSeries = $derived(series.filter(({ key }) => points[0]?.[key] != null));
	const hasPlays = $derived(
		points.some((point) => configuredSeries.some(({ key }) => (point[key] ?? 0) > 0))
	);
	const ticks = [0, 6, 12, 18, 23];
	const minuteFormat = new Intl.NumberFormat('en', { maximumFractionDigits: 2 });

	/**
	 * Format a local listening hour
	 * @param hour - Hour of the day from 0 to 23
	 * @returns A 12-hour clock label
	 */
	function formatHour(hour: number): string {
		return `${hour % 12 || 12} ${hour < 12 ? 'AM' : 'PM'}`;
	}
</script>

{#snippet hourTick({ props, index }: { props: ComponentProps<typeof ChartText>; index: number })}
	<ChartText
		{...props}
		textAnchor={index === 0 ? 'start' : index === ticks.length - 1 ? 'end' : 'middle'}
	/>
{/snippet}

<Card.Root class="min-w-0 bg-background">
	<Card.Header>
		<Card.Title>
			<h2 class="text-xl font-semibold tracking-tight">Average Listening Day</h2>
		</Card.Title>
	</Card.Header>
	<Card.Content class="h-52 sm:h-60">
		{#if result.loading}
			<Skeleton class="size-full" aria-label="Loading average listening day" />
		{:else if result.error || !result.ready || !hasPlays}
			<div
				class="flex h-full flex-col items-center justify-center gap-2 text-center text-sm text-muted-foreground"
			>
				{#if result.error}
					<p>Couldn’t load the average listening day.</p>
				{:else if configuredSeries.length === 0}
					<p>A saved time zone is needed to show listening hours.</p>
				{:else}
					<p>No recorded plays in this range for listeners with a saved time zone.</p>
				{/if}
			</div>
		{:else}
			<Chart.Container
				config={Object.fromEntries(configuredSeries.map((entry) => [entry.key, entry]))}
				class="aspect-auto size-full"
				role="img"
				aria-label="Estimated average listening minutes by hour of the day in each listener’s saved time zone"
			>
				<LineChart
					data={points}
					x="hour"
					xDomain={[0, 23]}
					yDomain={[0, null]}
					series={configuredSeries}
					seriesLayout="overlap"
					points={false}
					padding={{ left: 48, right: 12, bottom: 28, top: 8 }}
					props={{
						xAxis: { ticks, format: formatHour, tickLabel: hourTick, tickLabelProps: { dy: 8 } },
						yAxis: {
							ticks: 4,
							format: (value: number) => `${minuteFormat.format(value)}m`,
							tickLabelProps: { dx: -8 }
						},
						spline: { strokeWidth: 2 }
					}}
				>
					{#snippet tooltip()}
						<Chart.Tooltip labelFormatter={formatHour}>
							{#snippet formatter({ value, name, item })}
								<span class="size-2 shrink-0 rounded-full" style:background={item.color}></span>
								<span class="text-muted-foreground">{name}</span>
								<span class="ml-auto font-medium tabular-nums">
									{Number(value) > 0 && Number(value) < 0.01
										? '<0.01'
										: minuteFormat.format(Number(value))} min
								</span>
							{/snippet}
						</Chart.Tooltip>
					{/snippet}
				</LineChart>
			</Chart.Container>
		{/if}
	</Card.Content>
	<Card.Footer
		class={['min-h-5 flex-wrap gap-x-5 gap-y-1 text-sm leading-5', result.error && 'invisible']}
	>
		{#each series as { key, label, color } (key)}
			<div class="flex min-w-0 items-center gap-2">
				<span class="size-2 shrink-0 rounded-full" style:background={color}></span>
				<span class="min-w-0 truncate text-muted-foreground">{label}</span>
				{#if result.ready && !result.loading && points[0]?.[key] == null}
					{#if key === 'you'}
						<a href={resolve('/settings')} class="shrink-0 underline underline-offset-4">
							Set time zone
						</a>
					{:else}
						<span class="shrink-0 text-muted-foreground">Time zone unset</span>
					{/if}
				{/if}
			</div>
		{/each}
	</Card.Footer>
</Card.Root>
