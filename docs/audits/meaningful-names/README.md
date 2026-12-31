# Meaningful-names audit

Purpose: record of the audit that removed development-sequence names
(wave/phase/sprint numbers) from this repo, per the naming law in
[AGENTS.md](../../../AGENTS.md). Dependencies: none at runtime; this
directory is history and is allowlisted in the meaningful-names guard
(`tool/check_meaningful_names.sh`,
`test/meaningful_names_guard_test.dart`) precisely because it records
the old names.

Scope scanned: all 895 tracked files — paths, Dart identifiers,
classes, comments, strings/routes, docs; plus misplaced, duplicate,
orphan and broken-reference checks (imports/exports resolved against
the tree, doc path references checked).

Findings in short: 33 test files carried a wave number in the name
(all already domain-prefixed, so the suffix/prefix was stripped);
wave references lived only in comments and docs — no class, variable,
route or API field carried one, so no public API alias was needed.
The backend envelope schema name (`Wave6ObjectResponse` and friends)
appeared in comments and one test description and became
"data/object/list response envelope". Two orphan dashboard files and
two redundant `.gitkeep` placeholders were deleted. Everything else
flagged was evaluated and kept with a stated reason.

Files (columns: `path,issue,severity,action,new_path_or_name,status`):

- `meaningless-names.csv` — every sequence-named path and every file
  whose comments/docs mentioned a development sequence, plus
  evaluated-and-kept generic names.
- `misplaced-files.csv` — placeholders, duplicate basenames and
  identical files, each with its disposition.
- `broken-orphan.csv` — broken-reference scan result (none) and
  orphan files (dead ones deleted, public-API barrels kept).
- `rename-map.csv` — the exact old → new path map and deletions.
