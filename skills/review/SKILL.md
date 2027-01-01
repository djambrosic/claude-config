---
name: review
description: Review a pull request, branch or work in progress against what was asked, the repository's own rules and defects, including security, concurrency and performance, in this session, and report findings ranked by severity without posting. Use it instead of the built-in code-review skill whenever the user asks for a code review, a PR review or whether something is ready to merge, and before posting any review comment to GitHub.
---

# Review changes

Find what will hurt and leave out the rest. Doing what was asked comes first.

- Review yourself, with no subagent, and only when the user asks.
- Change nothing and post nothing.
- If this session wrote the code, say so at the top of the report.
- Write in English unless the user says otherwise.

## 1. Get the change

Committed and uncommitted together:

- **Pull request:** `gh pr view <n> --json title,body,reviews,statusCheckRollup,baseRefName`
  and `gh pr diff <n>`. Without `gh`: `git fetch origin && git diff origin/main...origin/<branch>`.
- **Branch or local work:** `git diff $(git merge-base origin/main HEAD)`, plus
  untracked files from `git status --short`.
- **Plan task:** diff from the commit in the brief's `Starts from:` line
  (`git log --grep -F "<title>" --format=%H -1`). Without one, review the whole
  branch and say so.

## 2. Get the context

- **What was asked:** the plan brief and its decisions, or the PR description.
  With neither, write it down from the original request, not the code, and
  **have the user confirm it before reviewing.**
- **Rules:** `CLAUDE.md` and what it points to, the module docs, and
  `~/.claude/plans/<project>/review-notes.md`. The repository's rules win over
  this skill.
- **State:** CI, whether the branch is behind its base, clashes with other open
  work, and what earlier reviewers said, so you do not repeat it.

## 3. Check

Skip what the change does not touch.

1. **Request:** each part done, missing or different; anything not asked for.
2. **Regressions:** everything that uses the changed code still works: callers,
   screens, jobs, API clients, stored data.
3. **Correctness:** edge cases, error paths, fallbacks that hide a missing
   value, contracts that differ from the rest of the codebase, claims in the
   description or docs that are not true.
4. **Security:** who can call this and whose data they can reach, untrusted
   input, injection, secrets or personal data in code, logs and responses.
5. **Concurrency:** double submits, two users changing the same record, check
   then write without a lock or unique index, missing transactions, jobs that
   run twice or retry halfway.
6. **Data:** migrations that lose data, lock a big table, break the version
   still running or cannot be rolled back.
7. **Performance:** queries in loops, missing indexes, unbounded lists, slow
   work inside a request, stale caches.
8. **Tests:** new behaviour is covered, and the test fails when it breaks.
9. **Code:** the written rules, logic that already exists elsewhere, business
   logic in the wrong layer, dead code, unclear names.
10. **Usability:** loading, empty and error states, clear labels, keyboard and
    screen reader use. APIs can be called correctly without reading their
    insides.

**A finding needs evidence:** the input, request or order of events that
triggers it and the damage, the written rule it breaks, or the exact place and
what it will cost. Without that, it goes under "Worth discussing".

Judge the code this change adds or touches, not old code around it.

## 4. Run the tests

When the change touches logic and CI is red or missing. Use a worktree in the
scratchpad for a PR or pushed branch, the working copy for local changes. Never
stash, check out or reset anything, and never reset a database.

## 5. Report

Most costly first. Say what breaks once; do not quote the code back. Leave out
empty sections, except the first and last.

```markdown
## Does it do what was asked
One line per part.

## Should change
**1. <The problem in one sentence>.** Where, what triggers it, what happens. **Fix:** ...

## Worth discussing

## Checked
One line: the areas checked, and what could not be checked and why.
```

## Posting

Only when the user asks. Read `references/github.md` first, and leave the
review pending for the user to submit.
