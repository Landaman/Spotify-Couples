import { loadModule, parse, walk, type UnifiedVisitor, type WalkContext } from 'plpgsql-parser';

/** Reports a rule violation and the SQL statement or function that contains it */
type ReportViolation = (context: WalkContext, message: string) => void;

/** SQL rules keyed by diagnostic name, with visitors for the nodes each rule checks */
const rules: Record<string, (report: ReportViolation) => UnifiedVisitor> = {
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

		const visitors = Object.entries(rules).map(([rule, createVisitor]) =>
			createVisitor(({ stmtIndex, functionName }, message) => {
				const line = statementLines[stmtIndex];
				const location = line === undefined ? file : `${file}:${line}`;
				const scope = functionName ? ` (${functionName})` : '';
				console.error(`${location}${scope}: [${rule}] ${message}`);
				process.exitCode = 1;
			})
		);
		walk(parsed, visitors);
	} catch (error) {
		console.error(`${file}: Could not lint SQL: ${String(error)}`);
		process.exitCode = 1;
	}
}

if (!process.exitCode) console.log(`Linted ${files.length} SQL files`);
