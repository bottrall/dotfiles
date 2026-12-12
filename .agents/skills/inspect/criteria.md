# Review Criteria

This is what a change gets graded on. The builder reads it before writing code, every reviewer applies it, and every validator checks findings against it.

## Priority

When two criteria really conflict on the same code, the higher-ranked one wins. A criterion only counts in a conflict if the concern meets the bar below. A hypothetical, minor or speculative concern doesn't outrank anything.

1. Correctness: the code does what the task needs and doesn't break what already worked.
2. Security: no exploitable defect in the changed code.
3. Rules compliance: the project's rule files are followed.
4. Performance: no major performance defect. Readability beats a small performance win.
5. Simplicity: nothing the change could drop or collapse, and idiomatic for its language and framework.

Some examples:

- A rule file requires dependency injection, and the simplicity lens sees the injected collaborator as needless indirection. Rules (3) beats simplicity (5), so keep the injection.
- A guard re-validates a value that was already validated at a trust boundary. Security only comes into it if the missing check would be a real defect. It wouldn't be, so simplicity (5) wins and the guard goes.
- A memoization cache makes a hot path faster but hides a stale-read bug. Correctness (1) beats performance (4), so fix or remove the cache.

## Lenses

Every lens only looks at the changed code. Pre-existing issues outside the diff are out of scope.

1. **Correctness.** Obvious, significant bugs in the diff: code that won't compile or parse (syntax, type errors, missing imports, unresolved references), or logic that will definitely give wrong results whatever the input. Judge it from the diff and the code it touches. A targeted check is fine (a typecheck, or the tests covering the changed files). A full-repo build or test suite isn't.

2. **Security.** Injection (SQL, command, template), broken authn or authz, secrets or credentials in code, unsafe deserialization, SSRF, path traversal, missing validation of untrusted input at a trust boundary, unsafe use of untrusted data, and similar.

3. **Rules compliance.** Audit the changed code against the discovered rule files. A rule file governs the files under its owning directory, unless the rule itself narrows that.

   Every rule check ends in a **catalog**: what the rule governs in this diff, with a verdict for each item. When the set is too big to list, give a count and the method used. Counts have to be reproducible from the diff (something you could `grep` for), and the catalog should be the coarsest one that still proves the audit happened, so a mostly compliant set becomes a count. A list of findings on its own can't tell "checked everything" apart from "checked nothing". The catalog can. The project's rule files define what gets governed. These criteria don't name anything.

   A non-compliant item is a finding at the bar below: Tier 1 if it's unambiguous, Tier 2 if it's a judgement call. For a principle rule (one that needs judgement, like a comment policy), assume every added item fails until you can say why it passes. For a comment, that means saying why a rename or restructure couldn't carry its meaning. The catalog then lists each item with that reason instead of a count.

   If a rule can't say what it governs, it isn't really a rule yet. Report the rule itself.

4. **Performance.** N+1 queries, missing pagination or indexes, accidental O(n²) or repeated work in loops, unnecessary allocations, blocking I/O on hot paths, and similar. Major issues only.

5. **Simplicity / idiom.** What the changed code could drop or collapse (dead code, redundant branches, needless abstraction, duplication), and where it goes against the idioms of its language or framework, going by the project's conventions and rule files. This also applies to the approach: a new mechanism (an event, a parameter, a special case, a sentinel) where an existing one would do, and, when a task was given, hunks the task doesn't need. Every finding names a concrete change and its replacement. "Could be cleaner" isn't a finding. Removing code that the diff made unused is Tier 2 at most, because it's the owner's call whether that cleanup belongs in this change.

## The bar

There are two tiers, and one question decides between them: is this certain, or is it a judgement call the owner would plausibly make?

### Tier 1: HIGH SIGNAL (sends the loop back)

Only flag a finding when at least one of these is true:

- The code will fail to compile or parse (syntax, type errors, missing imports, unresolved references).
- It will definitely give wrong results whatever the input (a clear logic error).
- It's a clear security or performance defect in the changed code.
- It's an unambiguous rule violation you can quote along with its file path.
- It's a concrete, clearly beneficial simplification or idiom fix with a specific replacement.

A false positive here can cost a whole build cycle, and it erodes trust.

### Tier 2: In-passing (reported, fixed without a cycle)

A judgement call on the changed code that's cheap and safe to apply:

- A classification from a principle rule's catalog, where the item fails a policy in the project's rule files in a way that takes judgement rather than matching a pattern. E.g. where a project has a comment policy: a comment that restates the code, repeats a type the signature already states, narrates history, or sits in the wrong place.
- A small departure from a written convention (naming, idiom), with a concrete replacement.

Tier 2 findings aren't adversarially validated and don't send the loop back. They get fixed in passing before launch. The bar for reporting one is lower: would the owner plausibly agree? A false positive costs seconds. Staying quiet means the owner catches it by hand after launch. Only the Rules and Simplicity lenses have a Tier 2, and a Tier 2 fix never adds a comment. Style preferences with nothing in a rule file or the project's conventions to back them aren't findings at either tier.

At either tier, don't flag issues that only show up for particular inputs or state nobody mentioned, speculative improvements, or anything that isn't real.

## Never flag (false-positive list)

- Pre-existing issues outside the diff.
- Something that looks like a bug but is correct.
- Issues a linter will catch. Don't run the linter to check.
- General code-quality gaps (e.g. missing test coverage), unless a rule file explicitly asks for it.
- Issues deliberately silenced in the code (e.g. a lint-ignore comment).

## For the builder

Before review, check your own diff against every lens at the stated bar, in priority order, and fix what you find. Don't add code just to head off a lens the bar wouldn't trigger. Defensive checks on trusted data, speculative abstractions or early optimisation swap a made-up finding for a real simplicity one. The same goes for comments: don't add one where a rename or restructure would carry the meaning.
