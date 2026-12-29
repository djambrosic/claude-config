---
name: review
description: Review a pull request, branch or work in progress against what was asked, the repository's own rules and defects, in this session, and report findings ranked by severity without posting. Use it instead of the built-in code-review skill whenever the user asks for a code review, a PR review or whether something is ready to merge, and before posting any review comment to GitHub.
---

# Review changes

Find what will hurt: the change does not do what was asked, breaks something
that worked, breaks a rule the repository wrote down, has a defect, claims
something untrue, or is hard to read, use or reuse. Leave out the rest.

Doing what was asked comes first. Clean code never makes up for a feature that
does not do its job.

- Review yourself, in this session, with no subagent, and only when the user
  asks.
- Change nothing and post nothing. The user decides what to fix and what goes
  out under their name.
- If this session wrote the code, say so at the top of the report, and judge
  it against the request, not what you remember meaning.
- Write in English unless the user says otherwise.

## 1. What to review

Committed and uncommitted changes together:

- **Pull request:** `gh pr view <n> --json title,body,reviews,statusCheckRollup,baseRefName`
  and `gh pr diff <n>`. Without `gh`: `git fetch origin && git diff origin/main...origin/<branch>`.
- **Branch or local work:** `git diff $(git merge-base origin/main HEAD)`, plus
  untracked files from `git status --short`.
- **One task of a plan:** the base is the commit named in the brief's
  `Starts from:` line (`git log --grep -F "<title>" --format=%H -1`). Without
  one, review the whole branch and say so.

## 2. What was asked

- **Plan task:** the brief - Goal, Try it, Tests, Not in this task, and the
  decisions it lists.
- **Someone else's PR:** its description, plus what the user said it is for.
- **Neither:** write a short description of what was asked from the original
  request, not the code. **Have the user confirm it before reviewing.**

## 3. Context

- The repository's rules (`CLAUDE.md` and what it points to) for the areas
  touched, the module docs, and review notes
  (`~/.claude/plans/<project>/review-notes.md` or wherever the rules say).
  A broken rule is a finding, and the rule is the evidence. If there are no
  rules, say so; do not invent any beyond the checks in step 4. Where the
  two disagree, the repository's rule wins.
- Whether CI is green, whether the branch is behind `main`
  (`git merge-base --is-ancestor origin/main <branch>`), and what earlier
  reviewers already said, so you do not repeat it.

## 4. Check

- **Against the request:** each part done, missing, or done differently from a
  decision; anything changed that was not asked for.
- **Regression:** find everything that uses the changed code (callers, screens,
  jobs, API clients, stored data) and check it still works. Name existing
  behaviour that changed without being asked for, or that no test protects.
- **Defects:** wrong results for some input, a contract that differs from the
  rest of the codebase, migrations and data changes that cannot be rolled
  back, tests that would still pass if the behaviour broke, docs the change
  makes wrong.
- **Claims** in the description: verify them by running the code, fetching the
  spec or comparing data with a script.
- **Other work in progress:** name which branch has to change if it clashes.
- **Code quality:**
  - Early returns: edge cases and errors leave first, so the main path is not
    nested inside `if`/`else`.
  - Ternaries and null coalescing only for one simple choice. Nested, chained
    or mixed ones become an `if` with an early return or a named function.
    Check too that a fallback does not hide a value that should never be
    missing.
  - Functions as small as possible, each with one job. A step with its own
    purpose becomes a private function named after what it does.
  - Clear names, no dead code, no needless queries or work, errors handled,
    and a fit with the code around it.
- **Reusability:** logic that already exists elsewhere is reused, not written
  again. Logic only one class needs stays in a private function. Logic that
  others need, or business logic stuck in a controller, component or command,
  goes in a service. Otherwise, do not ask for one.
- **Usability:** on screens, clear labels and errors, and loading, empty and
  failure states. For services and APIs, another developer can call it
  correctly without reading its insides.

**A finding needs evidence.** For behaviour, a concrete input and the damage it
causes. For code quality, reusability and usability, the exact place and what
it will cost: "the same price calculation is in two files, so a fix in one
misses the other". If you cannot show that, it goes under "Worth discussing".

Judge the code this change adds or touches, not old code around it.

## 5. Tests

Run them when the change touches logic and CI is red or missing, using the
project's test command. For a PR or pushed branch, run them in a worktree in
the scratchpad. For local changes, run them in the working copy. Never stash,
check out or reset anything, and never reset a database. Report what you could
not run.

## 6. Report

Most costly first. Say what breaks once; do not quote the code back.

```markdown
## Does it do what was asked
One line per part: done, missing or different; plus anything not asked for.

## Regressions
What worked before and no longer does, and where. If none, say what you checked.

## Should change
**1. <The problem in one sentence>.** Where, what input or cost, what happens. **Fix:** ...

## Worth discussing
Design questions and what you could not verify.

## Minor
One line each.

## Could not check
What was not run or verified, and why.
```

## Posting

Only when the user asks. Read `references/github.md` first, and leave the
review pending for the user to submit.
