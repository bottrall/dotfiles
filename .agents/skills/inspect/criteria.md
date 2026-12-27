# Review Criteria

What a change gets graded on. The builder checks its own work against all of it, each reviewer owns one lens, and validators check findings against it. Every lens applies the bar and the false-positive list below.

## Priority

When two criteria really conflict on the same code, the higher one wins. A concern only counts in a conflict if it meets the bar. A hypothetical or minor one doesn't outrank anything.

1. Correctness: the code does what the task needs and doesn't break what already worked.
2. Security: no exploitable defect in the changed code.
3. Rules compliance: the project's rule files are followed.
4. Performance: no major performance defect. Readability beats a small win.
5. Simplicity: nothing the change could drop or collapse, and idiomatic for its language and framework.

E.g. a rule file requires dependency injection and simplicity sees it as needless indirection: rules wins, so keep it. A guard re-validates a value already validated at a trust boundary: the missing check wouldn't be a real security defect, so simplicity wins and the guard goes.

## Lenses

1. **Correctness.** Obvious, significant bugs in the diff: code that won't compile or parse (syntax, types, missing imports, unresolved references), or logic that's wrong whatever the input. A targeted check is fine (a typecheck, or the tests for the changed files). A full build or test suite isn't.

2. **Security.** Injection (SQL, command, template), broken authn or authz, secrets in code, unsafe deserialization, SSRF, path traversal, unvalidated untrusted input at a trust boundary, and similar.

3. **Rules compliance.** Audit the changed code against the discovered rule files. A rule file governs everything under its owning directory unless the rule narrows that.

   Every rule check ends in a **catalog**: what the rule governs in this diff, with a verdict for each item. When the set is too big to list, give a count you could reproduce with `grep` and the method. Use the coarsest catalog that still proves the audit happened, so a mostly compliant set becomes a count.

   Grade a non-compliant item against the bar. For a principle rule (one that needs judgement, like a comment policy), assume every added item fails until you can say why it passes. For a comment, that's why a rename or restructure couldn't carry its meaning. The catalog lists each item with that reason instead of a count.

   If a rule can't say what it governs, report the rule itself.

4. **Performance.** N+1 queries, missing pagination or indexes, accidental O(n²) or repeated work in loops, unnecessary allocations, blocking I/O on hot paths, and similar. Major issues only.

5. **Simplicity / idiom.** What the changed code could drop or collapse (dead code, redundant branches, needless abstraction, duplication), and where it goes against its language's or framework's idioms as the project uses them. That includes the approach: a new mechanism (an event, a parameter, a special case, a sentinel) where an existing one would do, and hunks the task doesn't need. Every finding names a concrete replacement. Removing code the diff made unused is Tier 2 at most, since it's the owner's call whether it belongs in this change.

## The bar

Does the code do the wrong thing, or could it hide a bug? If that's certain, it's Tier 1. Anything else worth fixing is Tier 2, however clear it is.

### Tier 1: HIGH SIGNAL (sends the loop back)

- It won't compile or parse.
- It will definitely give wrong results.
- It's a clear security or performance defect.
- It's an unambiguous rule violation you can quote with its file path, or a simplification or idiom fix with a specific replacement, and the code as written does the wrong thing or could hide a bug (e.g. a swallowed error, a test that can't fail, or two copies of the same logic that have to stay in step).
- It's documentation that makes a false promise people would rely on, e.g. about security or privacy.
- It adds a line to `AGENTS.md` that is neither something every session needs from the start (the project layout never is) nor a project-wide rule that takes judgement and can't be linted. This belongs to the Simplicity lens, the fix is to delete the line, and it only applies when the change is mine and the task didn't ask for the line.

A false positive here can cost a whole build cycle.

### Tier 2: In-passing (reported, fixed without a cycle)

Worth fixing, but not worth another review. Only the Rules and Simplicity lenses have one: a rule violation, simplification or idiom fix that misses the Tier 1 bar, with a concrete replacement. E.g. stale docs, a mechanical test-style fix (naming, order, layout), or a comment that restates the code, repeats the signature, narrates history or sits in the wrong place.

The bar is whether the owner would plausibly agree. A false positive costs seconds, and a miss means I catch it by hand. A Tier 2 fix never adds a comment.

## Never flag (false-positive list)

- Pre-existing issues outside the diff.
- Something that looks like a bug but is correct.
- Issues that only show up for inputs or state nobody mentioned, speculative improvements, or style preferences nothing in the project backs.
- Issues a linter will catch. Don't run the linter to check.
- General quality gaps (e.g. missing tests), unless a rule file asks for it.
- Issues deliberately silenced in the code (e.g. a lint-ignore comment).

## For the builder

Before review, check your own diff against every lens in priority order and fix what you find. Don't add code to head off a lens the bar wouldn't trigger (defensive checks on trusted data, speculative abstractions, early optimisation), and don't add a comment where a rename or restructure would do.
