# build: OpenSpec notes

For repos with `openspec/config.yaml` at the root. The change's plan files ship in the same PR as the code, and the change stays unarchived until the PR is approved. Archiving is `land`'s job, so never archive here.

Use the repo's OpenSpec skills if the harness has them (`openspec-propose`, `openspec-apply-change`, `openspec-update-change`). Otherwise drive it with the CLI: `openspec new change <name>`, then `openspec instructions <artifact> --change <name>` for each artifact, and `openspec instructions apply --change <name>` to build. Either way, `openspec/config.yaml` adds the repo's own rules to every step, so follow what it prints.

## Phase 1: the change

After getting onto the branch, run `openspec list --json`.

- One change: it's this task's plan. Use it.
- None: propose one before Phase 2, named after the branch. If the repo has a lighter schema for small changes (`openspec schemas`) and the task fits what that schema says it's for, use it. Otherwise use the default.
- More than one, and none clearly matches the task: stop and ask which one this is.

Report the change name and its schema.

## Phase 2: build from the plan

- Cycle 1: work through `tasks.md` and tick each task when its check passes. If the schema has no task list, build straight from the artifacts it does have.
- Later cycles: if a finding or CI failure changes what users see, a decision or the scope, update the plan first (a spec scenario, `design.md` or `proposal.md`). Add any new tasks unticked, then fix the code and tick them. A fix users won't notice, like a rename or a refactor, leaves the plan alone.
- Work this PR won't finish: record it the way the repo's config says. If it doesn't say, leave the task unticked and hand back instead of guessing. Deferring a task is a design decision, so list it under **Decisions to check**.
- Assumptions or open questions the plan records go under **Decisions to check** too, along with the answer you assumed.
- Step 3: the change folder counts as touched files, so format it like any other Markdown, and run `openspec validate <change> --strict`.

## 4a. Launch

Add anything `openspec/config.yaml` asks of the PR description.

## 4b. CI

Some repos run a check that fails while a change is unarchived. A failure that's only because this PR's change isn't archived yet is expected. Count it as passed and say so in the report. Anything else that check reports is a real failure.

## Success report

Add `- **OpenSpec:** <change> (<schema>), unarchived until the PR is approved`.
