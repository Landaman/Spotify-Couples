import { loadModule, parse, walk, type UnifiedVisitor, type WalkContext } from 'plpgsql-parser';

/** Reports a rule violation and the SQL statement or function that contains it */
type ReportViolation = (context: WalkContext, message: string) => void;

/** A lint rule for current schemas and migrations from its starting version onward */
interface SqlRule {
	/** First migration timestamp checked by this rule, inclusive */
	startingVersion: string;
	/** How a violation affects the lint command */
	severity: 'warn' | 'error';
	/** Build the SQL visitor with a reporter for the current file */
	visitor: (report: ReportViolation, file: string) => UnifiedVisitor;
}

const rules: Record<string, SqlRule> = {
	'no-default-parameters': {
		startingVersion: '20261225000000',
		severity: 'warn',
		visitor: (report) => ({
			CreateFunctionStmt: ({ node }, context) => {
				const name = (node.funcname ?? [])
					.map((part: { String?: { sval: string } }) => part.String?.sval)
					.join('.');
				for (const parameter of node.parameters ?? []) {
					const argument = parameter.FunctionParameter;
					if (!argument?.defexpr) continue;
					report(
						context,
						`Pass ${argument.name ?? 'the argument'} explicitly when calling ${name} instead of declaring a default.`
					);
				}
			}
		})
	},

	'named-exceptions': {
		startingVersion: '20261225000000',
		severity: 'error',
		visitor: (report, file) => ({
			PLpgSQL_stmt_raise: ({ node }, context) => {
				// PostgreSQL's ERROR level includes RAISE EXCEPTION and bare rethrows
				if (
					node.elog_level !== 21 ||
					(!node.condname && !node.options && !node.params && node.message === undefined)
				)
					return;
				if (node.message && /^[A-Z][a-zA-Z0-9]*$/.test(node.message) && !node.params?.length)
					return;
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
		})
	},
	'table-alias-length': {
		startingVersion: '20261207000000',
		severity: 'error',
		visitor: (report) => ({
			Alias: ({ node }, context) => {
				const alias: string = node.aliasname;
				if ([...alias].length !== 1) return;

				report(
					context,
					`Single-character table alias ${JSON.stringify(alias)}. Prefer the full table name or a descriptive alias.`
				);
			}
		})
	}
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

		// Compare only the timestamp so renaming a migration cannot change its rules
		const version = /^supabase\/migrations\/(\d{14})[_.]/.exec(file)?.[1];
		const visitors = Object.entries(rules)
			.filter(([, rule]) => !version || version >= rule.startingVersion)
			.map(([name, rule]) =>
				rule.visitor(({ stmtIndex, functionName }, message) => {
					const line = statementLines[stmtIndex];
					const location = line === undefined ? file : `${file}:${line}`;
					const scope = functionName ? ` (${functionName})` : '';
					const diagnostic = `${location}${scope}: [${name}] ${message}`;
					if (rule.severity === 'warn') {
						console.warn(`Warning: ${diagnostic}`);
						return;
					}
					console.error(diagnostic);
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
