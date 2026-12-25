import { loadModule, parse, walk, type UnifiedVisitor, type WalkContext } from 'plpgsql-parser';

/** Reports a rule violation and the SQL statement or function that contains it */
type ReportViolation = (context: WalkContext, message: string) => void;

/** SQL rules keyed by diagnostic name, with visitors for the nodes each rule checks */
const rules: Record<string, (report: ReportViolation, file: string) => UnifiedVisitor> = {
	'no-default-parameters': (report, file) => ({
		CreateFunctionStmt: ({ node }, context) => {
			const name = (node.funcname ?? [])
				.map((part: { String?: { sval: string } }) => part.String?.sval)
				.join('.');
			for (const parameter of node.parameters ?? []) {
				const argument = parameter.FunctionParameter;
				if (!argument?.defexpr) continue;
				// Preserve existing published signatures until those RPCs change
				if (
					file === 'supabase/schemas/dashboard_rpcs.sql' &&
					['public.get_top_artists', 'public.get_top_genres'].includes(name) &&
					['listener', 'range_days'].includes(argument.name ?? '')
				)
					continue;
				if (
					file === 'supabase/schemas/listener_settings.sql' &&
					name === 'public.set_listener_time_zone' &&
					argument.name === 'listener_time_zone'
				)
					continue;
				report(
					context,
					`Pass ${argument.name ?? 'the argument'} explicitly when calling ${name} instead of declaring a default.`
				);
			}
		}
	}),

	'named-exceptions': (report, file) => ({
		PLpgSQL_stmt_raise: ({ node }, context) => {
			// PostgreSQL's ERROR level includes RAISE EXCEPTION and bare rethrows
			if (
				node.elog_level !== 21 ||
				(!node.condname && !node.options && !node.params && node.message === undefined)
			)
				return;
			if (node.message && /^[A-Z][a-zA-Z0-9]*$/.test(node.message) && !node.params?.length) return;
			// These existing errors predate the named exception convention
			if (
				file === 'supabase/schemas/pairings.sql' &&
				context.functionName === 'private.check_user_has_one_pairing' &&
				node.message === 'UUID % already has a pairing'
			)
				return;
			if (
				file === 'supabase/schemas/user_spotify_tokens.sql' &&
				context.functionName === 'public.process_spotify_refresh_token' &&
				node.message === 'Account no longer exists'
			)
				return;
			report(
				context,
				'Use a stable PascalCase exception name and put explanatory text in USING DETAIL.'
			);
		}
	}),
	'table-alias-length': (report) => ({
		Alias: ({ node }, context) => {
			const alias: string = node.aliasname;
			if ([...alias].length !== 1) return;

			report(
				context,
				`Single-character table alias ${JSON.stringify(alias)}. Prefer the full table name or a descriptive alias.`
			);
		}
	})
};

await loadModule();

const files = (
	await Array.fromAsync(new Bun.Glob('supabase/{schemas,migrations}/**/*.sql').scan())
).sort();

const reads = await Promise.allSettled(files.map((file) => Bun.file(file).text()));

for (const [index, read] of reads.entries()) {
	const file = files[index];
	try {
		if (read.status === 'rejected') throw read.reason;
		const sql = read.value;
		const parsed = parse(sql);
		// PostgreSQL records statement offsets in UTF-8 bytes
		const source = Buffer.from(sql);
		const statementLines = (parsed.sql.stmts ?? []).map(
			({ stmt_location = 0 }) => source.subarray(0, stmt_location).toString().split('\n').length
		);

		for (const { stmtIndex, message } of parsed.errors) {
			console.error(`${file}:${statementLines[stmtIndex]}: Could not parse PL/pgSQL: ${message}`);
			process.exitCode = 1;
		}

		for (const fn of parsed.functions) {
			for (const { error } of fn.plpgsql.errors) {
				console.error(
					`${file}:${statementLines[fn.stmtIndex]}: Could not parse embedded SQL: ${error}`
				);
				process.exitCode = 1;
			}
		}

		// Keep historical migrations reproducible while enforcing new conventions going forward
		const historical =
			file.startsWith('supabase/migrations/') &&
			file <= 'supabase/migrations/20261212035000_name_authentication_exceptions.sql';
		const visitors = Object.entries(rules)
			.filter(([rule]) => !historical || rule === 'table-alias-length')
			.map(([rule, createVisitor]) =>
				createVisitor(({ stmtIndex, functionName }, message) => {
					const line = statementLines[stmtIndex];
					const location = line === undefined ? file : `${file}:${line}`;
					const scope = functionName ? ` (${functionName})` : '';
					console.error(`${location}${scope}: [${rule}] ${message}`);
					process.exitCode = 1;
				}, file)
			);
		walk(parsed, visitors);
	} catch (error) {
		console.error(`${file}: Could not lint SQL: ${String(error)}`);
		process.exitCode = 1;
	}
}

if (!process.exitCode) console.log(`Linted ${files.length} SQL files`);
