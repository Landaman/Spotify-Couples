<script lang="ts">
	import * as Card from '#lib/components/ui/card/index.js';
	import * as Chart from '#lib/components/ui/chart/index.js';
	import { Skeleton } from '#lib/components/ui/skeleton/index.js';
	import { Text as ChartText, LineChart } from 'layerchart';
	import type { ComponentProps } from 'svelte';
	import { TopListensListener } from '../shared';
	import { getListeningTime } from './listening-time.remote';
	import { ListeningTimeBucketFormats } from './shared';

	/** Dashboard filters and display name for the listening time card */
	interface Props {
		/** Number of days to include, or null for all time */
		rangeDays: number | null;
		/** Browser time zone used to group plays into calendar buckets */
		browserTimeZone: string;
		/** Dashboard listener selection */
		listener: TopListensListener;
		/** Name of the other listener */
		partnerName: string;
	}

	const { rangeDays, browserTimeZone, listener, partnerName }: Props = $props();
	const result = $derived(getListeningTime({ rangeDays, browserTimeZone }));
	const data = $derived(result.current?.buckets ?? []);
	const series = $derived(
		(
			[
				{ key: 'you', label: 'You', color: 'var(--color-teal-600)' },
				{ key: 'partner', label: partnerName, color: 'var(--color-indigo-500)' }
			] as const
		).filter(({ key }) => listener === 'combined' || key === listener)
	);
	const points = $derived(
		data.map(({ user_duration_ms, partner_duration_ms }, index) => ({
			index,
			you: user_duration_ms / 60_000,
			partner: partner_duration_ms / 60_000
		}))
	);
	const totals = $derived({
		you: result.current?.user_total_duration_ms ?? 0,
		partner: result.current?.partner_total_duration_ms ?? 0
	});
	const hasPlays = $derived(series.some(({ key }) => totals[key] > 0));
	const lastIndex = $derived(points.length - 1);
	const ticks = $derived(
		lastIndex < 2 ? points.map(({ index }) => index) : [0, Math.floor(lastIndex / 2), lastIndex]
	);

	/**
	 * Align endpoint date labels inward to keep them inside the plot
	 * @param index - Position in the displayed ticks
	 * @returns Text anchor for the tick label
	 */
	function getTickLabelAnchor(index: number): 'start' | 'middle' | 'end' {
		if (ticks.length === 1) return 'middle';
		if (index === 0) return 'start';
		if (index === ticks.length - 1) return 'end';
		return 'middle';
	}

	/**
	 * Format a duration for the total and tooltip
	 * @param milliseconds - Estimated duration in milliseconds
	 * @returns Duration in hours and minutes
	 */
	function formatDuration(milliseconds: number): string {
		const minutes = Math.round(milliseconds / 60_000);
		if (!minutes && milliseconds > 0) return '<1 min';
		const hours = Math.floor(minutes / 60);
		return hours ? `${hours} hr ${minutes % 60} min` : `${minutes} min`;
	}
</script>

{#snippet dateTick({ props, index }: { props: ComponentProps<typeof ChartText>; index: number })}
	<ChartText {...props} textAnchor={getTickLabelAnchor(index)} />
{/snippet}

<Card.Root class="min-w-0 bg-background">
	<Card.Header>
		<Card.Title><h2 class="text-xl font-semibold tracking-tight">Listening Time</h2></Card.Title>
	</Card.Header>
	<Card.Content class="h-52 sm:h-60">
		{#if result.loading}
			<Skeleton class="size-full" />
		{:else if result.error || !result.ready || !hasPlays}
			<p class="flex h-full items-center justify-center text-center text-sm text-muted-foreground">
				{result.error ? 'Couldn’t load listening time.' : 'No recorded plays in this range.'}
			</p>
		{:else}
			{@const { resolved_bucket_size: bucketSize } = result.current}
			<!-- Bucket dates are already local calendar dates. Preserve the date when formatting -->
			{@const dates = new Intl.DateTimeFormat('en', {
				timeZone: 'UTC',
				...ListeningTimeBucketFormats[bucketSize]
			})}
			{@const formatBucket = (index: number) =>
				data[index] ? dates.format(new Date(data[index].bucket)) : ''}
			{@const showHours = points.some((point) => series.some(({ key }) => point[key] >= 60))}
			{@const chartPoints = showHours
				? points.map(({ index, you, partner }) => ({ index, you: you / 60, partner: partner / 60 }))
				: points}
			<Chart.Container
				config={Object.fromEntries(series.map((entry) => [entry.key, entry]))}
				class="aspect-auto size-full"
				role="img"
				aria-label={`Estimated listening time by ${bucketSize} in ${browserTimeZone}. ${series.map(({ key, label }) => `${label}: ${formatDuration(totals[key])}`).join(', ')}`}
			>
				<LineChart
					data={chartPoints}
					x="index"
					xDomain={lastIndex === 0 ? [-1, 1] : [0, lastIndex]}
					{series}
					seriesLayout="overlap"
					points={lastIndex === 0 ? { r: 4 } : false}
					padding={{ left: showHours ? 56 : 44, right: 12, bottom: 28, top: 8 }}
					props={{
						xAxis: { ticks, format: formatBucket, tickLabel: dateTick, tickLabelProps: { dy: 8 } },
						yAxis: {
							ticks: 4,
							format: (value: number) => `${value}${showHours ? 'h' : 'm'}`,
							tickLabelProps: { dx: -8 }
						},
						spline: { strokeWidth: 2 }
					}}
				>
					{#snippet tooltip()}
						<Chart.Tooltip labelFormatter={formatBucket}>
							{#snippet formatter({ value, name, item })}
								<span class="size-2 shrink-0 rounded-full" style:background={item.color}></span>
								<span class="text-muted-foreground">{name}</span>
								<span class="ml-auto font-medium tabular-nums">
									{formatDuration(Number(value) * (showHours ? 3_600_000 : 60_000))}
								</span>
							{/snippet}
						</Chart.Tooltip>
					{/snippet}
				</LineChart>
			</Chart.Container>
		{/if}
	</Card.Content>
	<Card.Footer class={['h-5 gap-5 text-sm leading-5', result.error && 'invisible']}>
		{#each series as { key, label, color } (key)}
			<div class="flex min-w-0 items-center gap-2">
				<span class="size-2 shrink-0 rounded-full" style:background={color}></span>
				<span class="min-w-0 truncate text-muted-foreground">{label}</span>
				{#if result.loading}
					<Skeleton class="h-3 w-16 shrink-0" />
				{:else}
					<span class="shrink-0 font-medium tabular-nums">{formatDuration(totals[key])}</span>
				{/if}
			</div>
		{/each}
	</Card.Footer>
</Card.Root>
