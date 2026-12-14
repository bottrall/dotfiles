# land: OpenSpec notes

For repos with `openspec/config.yaml` at the root. A change is archived once its PR is approved, as the last commit before merge. Archiving merges the change's spec delta into `openspec/specs/` and files the change under `openspec/changes/archive/`. Archive after approval, not before, because review can still change the plan.

Use the repo's `openspec-archive-change` skill if the harness has it. Otherwise run `openspec instructions archive --change <name>` and follow what it prints, then `openspec archive <name> --yes`.

## 1. Preflight

On the PR branch, run `openspec list --json` and note any unarchived changes for 2f. Report them.

## 2b and 2e. Fixes and the plan

A small fix that changes nothing users see leaves the plan alone. If a fix would change a spec scenario, a design decision or the scope, it isn't small, so it's a stop.

## 2c. CI

Some repos run a check that fails while a change is unarchived. A failure that's only because this PR's change isn't archived yet isn't a fix to make here. 2f handles it. Anything else that check reports is triaged like any other failure.

## 2f. Archive, then merge

When the PR is ready apart from that unarchived-change failure, archive before merging:

1. If `tasks.md` has unticked boxes, tick the ones the diff shows are done. If any are still open, stop, because deferring them is my call.
2. Archive each unarchived change. If the repo's config asks for confirmation first, stop with the summary it asks for, unless I've already confirmed it in this conversation.
3. Format the main specs the archive changed and the new archive folder, and only those paths.
4. Commit only `openspec/`, the way `launch` does (e.g. `chore: archive <change>`), and push. This doesn't count against the fix cap.
5. If the push dismissed an approval, re-request it as 2e says. Then wait, and merge on a later pass.

If review changes the design after the change is archived, stop and hand back.
