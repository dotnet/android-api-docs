---
name: docs
description: Run Android API documentation campaigns with parallel sessions, deadlines, reviews, protected auto-merge, and archival.
---

# Docs

## 1. Start with the defaults

Read current repository instructions and `tools\importer.md`. Before assigning
or implementing an issue, read [implementation.md](references/implementation.md)
and [claim-review.md](references/claim-review.md).

A request to start a documentation campaign uses these defaults; the user need
not name this skill. Do not ask them to repeat the workflow. Explicit changes
override defaults. Discussing example commands, editing the skill or asking for
status does not start work.

| Setting | Default |
| --- | --- |
| Issues | Find 12 open Android API namespace documentation issues |
| Workers | One isolated worker per issue; up to 12 concurrent |
| Reviews | Claude Opus 5.5 (`claude-opus-5.5`) for rubber-duck review, then Copilot, then `dalexsoto` |
| Human ping | Post exactly `@dalexsoto review` and formally request review |
| PRs | Keep each PR to about 120 changed files or fewer; set native protected squash auto-merge immediately after opening |
| Finish | Verify merge and issue closure, then archive each finished worker |
| Limits | Fixed batch unless a timed campaign is requested; no schedules or Agent merge |

**"Start a 12 session campaign until 6am tomorrow"** means keep up to 12 issue
workers active, selecting replacement issues after finished workers merge,
close their issues and are archived. Resolve "tomorrow" from the current date
in the user's timezone, or the session's local timezone if none was specified.
State the absolute cutoff and timezone once; no repeated setup questions.
At 6am, stop new assignments and active campaign monitoring, retain native
auto-merge on pending PRs, and report unfinished work. Do not cancel PRs or
archive unfinished workers. Already assigned workers may finish their own
issues through review and merge. This does not authorize schedules.

Request worker idle notifications. Keep the coordinator running until the
cutoff, checking live PR state at bounded intervals while workers await review.
This is monitoring within the requested run, not a scheduled automation.
If the host cannot keep the run active, report that limit; do not promise
continuous replacement or an exact-time cutoff report based only on notifications.

Select the oldest eligible issues first unless the user gives a priority.
Read their scope and confirm remaining placeholders. Skip issues already
covered by an active worker or open PR, unrelated issues and empty scopes.
If fewer than 12 qualify, use those available and report the shortage.

Record the selected issues, namespaces, settings and decision sources/times
in session storage. Label coordinator choices separately from user changes.
For a timed run, record the absolute deadline/timezone and unfinished-PR policy.
Do not add permissions beyond this workflow or the user's explicit changes.

"No automation, I'll oversee" prohibits schedules; it does not cancel an
existing request for native PR auto-merge. Keep that merge intent unless explicitly
revoked. Native auto-merge does not authorize schedules or Agent merge.

Track each issue in a second table:

| Issue / worker | Scope and evidence paths | PR / head | Reviews, checks, auto-merge | Dependency | Status / blocker |
| --- | --- | --- | --- | --- | --- |
| Current IDs | File/Docs/placeholder counts; reports | URL / SHA | Requests, comment IDs, reactions, results | PR and wake condition | See completion steps below |

Update both tables when state changes. On resume, check existing workers and
live PR state before starting replacements. For a status-only request, report
current state without starting work.

## Check the campaign before assigning workers

### Confirm the reviewer model

Before any campaign dry run or issue assignment, check the required rubber-duck
model once for the campaign. Use the review defaults unless the user changed
them. Skip this check if no rubber-duck review is required.

If `task` supports the required model ID, run a short `rubber-duck` probe with
that exact `model` and no file changes or external actions. Give each probe
and review a unique task name. The probe must complete, and the `task` result
or `read_agent` status for that agent ID must identify the same model as the
one that ran. If the task result omits the agent ID, find the exact task name
with `list_agents` scoped to `children`. If there is no unique match, the
model is not confirmed. A model listed in the tool options, the requested
ID alone, the agent's own text, and `assistant_usage_events` do not prove which
model ran.

If the model is unsupported, rejected, or cannot be confirmed, report why.
If the required model is already `gemini-4-neon` or `task` does not support
`gemini-4-neon`, stop: there is no fallback. Otherwise, the coordinator uses
`ask_user` once to offer `gemini-4-neon` for the entire campaign or to stop.
Do not assign workers while waiting. Stop if the user declines or chooses to
stop. If the user selects the fallback, verify it once with the same check.
If it cannot be confirmed, stop and report the blocker without asking again.

Record the required model, check results and evidence, user decision if needed,
and verified model in session storage as they become known. On resume, use the
recorded state rather than repeating a check or question. Give the same verified
model to every worker, including replacements.

### Preview importer changes

Before starting parallel workers, run a full-repository dry run over `docs\xml`
with the intended importer mode and patterns. Set the dry-run reporting limit
high enough to include all candidates. Retain and review both reports in session
storage; do not apply repository-wide changes.

Review a sample of proposed edits against the original prose, surrounding
context and exact target bindings. Cover each replacement form and include
receiver identity, overload selection, getter/setter meaning, line breaks and
visible link labels. A valid DocId alone does not prove a correct reference.
If the sample finds a rule defect, fix it, add a focused self-test, and repeat
the dry run and sample review before starting workers.

Use the preview's distinct changed-file counts to divide the work. Keep each PR
to about 120 changed files or fewer so reviewers can inspect the complete diff.
`--max-changes` limits repairs, not files. Count distinct output paths across
all batches in the PR; if a preview exceeds the file limit, divide it into
file-scoped batches and check the cumulative path count before each apply.
Keep each apply bounded as required by the implementation reference.
When an issue needs several PRs, keep one worker responsible for the issue and
process recorded file partitions in order. Open each later PR from the updated
default branch after the prior PR merges. Keep every earlier PR non-closing.
The last PR can close the issue only after the earlier parts merge, their
changes are included in its branch, and the complete issue passes the full-issue
checks. Do not mark the issue complete or release its worker before then.

## 2. Assign one issue per worker

Use an isolated default-base worktree. Change the base only if requested or
needed for a dependency. Send a standalone kickoff with these fields filled:

```text
User request: "<relevant exact request>"
Assignment: <issue URL>, <exact namespace>, <namespace file>.
User requirements: <scope, permissions, review order, merge method>.
Coordinator choices: <implementation decisions>.
Reviewer model: <verified campaign model and decision source, or no model required>.
For each required rubber-duck review, set task.model to that exact model and
verify it from tool metadata. If verification fails, report the blocker without
substituting or asking the user.
Read: current repository instructions, tools\importer.md,
.github\skills\docs\SKILL.md (review instructions),
.github\skills\docs\references\implementation.md, and
.github\skills\docs\references\claim-review.md.
Complete the full namespace and verify it as specified in that reference.
Review cycle: <reviewer order, exact ping, requirements after corrective pushes>.
Limits: <deadline, unfinished-work policy, dependencies, archival permission>.
Report: counts before/after, changed paths, unresolved channels, checks, reviewer model evidence,
session-storage paths for cache/reports/sources, and PR/head/review state.
Do not expand the assignment, schedule or enable Agent merge without permission.
```

## 3. Verify, publish and review

Require the full-scope checks in the implementation reference before calling
an issue ready. A partial import or zero candidates is not completion.

Before each review request, do the claim check in
[claim-review.md](references/claim-review.md). Run
`pwsh .github\skills\docs\scripts\changed-claims.ps1`. Give a source-backed
reason for each sentence that it lists, or keep the sentence.

For each required rubber-duck review, select the verified campaign model
explicitly and confirm it ran from tool metadata as in the campaign check.
Record that evidence with the review. If the reviewer cannot run or the actual
model cannot be confirmed, report the review blocker to the coordinator. Do not
substitute a model, ask the user again, or count that review as complete.
In the review prompt, tell the reviewer to read
`.github\skills\docs\references\claim-review.md` and to apply its three rules
and its review checklist to the complete diff. Give the reviewer the script
output and your recorded reasons. Tell it to report each lost version scope,
each Java SE or upstream claim that Android contradicts, and each correct
caveat that the change removed.
Fix findings and repeat affected checks.

If publication is authorized, open a PR for the verified scope after verification,
keeping it to about 120 changed files or fewer. Include scope, sources, checks
and the "Removed or changed claims" section from the claim check.
Use a `Fixes` reference only for the last part, after the other parts merge,
their changes are included in its branch, and the complete issue passes its
checks. Until then, use a non-closing issue reference. A partial fix must not
claim to close the issue.

Read live PR/head state, reviews, unresolved threads, comments, reactions,
checks, conflicts and `autoMergeRequest`. Finish relevant pagination in small
pages; avoid large nested GraphQL queries.

Follow the recorded review order:

1. Request Copilot. Fix findings and reply/resolve in the original inline
   threads, not top-level comments.
2. Push corrections normally and request fresh reviews for the new head.
   Do not assume previous approvals still meet protection requirements.
3. After Copilot clears, formally request `dalexsoto` and post exactly
   `@dalexsoto review` once, unless the user specified a different reviewer.
4. After human-requested corrections, repeat the cycle, including one required
   ping after Copilot clears. Rerun the required rubber-duck review first for
   substantive documentation or importer changes. Record head SHA, request and
   comment IDs.

Do not repeat a pending ping. If the user asks for an additional ping, post it
once per target PR and verify each comment's ID and text.

For acknowledgement questions, check reactions on the exact ping and other
relevant comments, including `EYES` and the reacting identity. A reaction is
not approval; no written review does not mean no acknowledgement. Use submitted
review evidence to report approval.

Set native protected squash auto-merge immediately after opening each campaign PR.

## 4. Handle conflicts and failures

Send new conflicts to the owner promptly. Sequence overlapping importer work;
merge current main normally and retain sibling rules, tests and docs. Do not
rebase without permission. Repeat the full isolated importer suite and full
namespace zero-placeholder/byte-preservation checks. Use the verified campaign
model for required rubber-duck integration reviews. Get fresh Copilot/human
reviews and retain or re-enable native auto-merge.

Record prerequisite PRs. Wake a waiting worker as soon as live state confirms
its prerequisite merged. Never message an archived session.

Use logs to separate publishing failures from documentation errors.
Use `az devops` for Azure DevOps builds and `binlogtool` for binlogs.
Try supported retries first. With permission and evidence of a transient
external failure, one tree-identical normal empty commit can be a last resort;
record why and request fresh reviews. Do not loop retries, hide failures with
publishing configuration changes, or claim a failed check passed.

## 5. Confirm completion, then archive

Track these states separately:

| State | Required evidence |
| --- | --- |
| Implementing / blocked | Remaining channels or specific blocker |
| Implementation ready | Full scope, zero placeholders, preservation and passing tests |
| Awaiting review / merge | Current head, reviews, checks and native auto-merge state |
| Merged | Live `MERGED` state, commit and time |
| Issue closed | Live linked issue closure |
| Archived | Permission, no work lost, archive-tool success |

Before archival, check local/remote state for uncommitted or unpushed work,
open PRs, needed artifacts, remaining duties, Agent merge and schedules.
Retain or transfer needed work and evidence. Confirm merge and issue closure,
archive with permission, and check tool success. Idle is not finished.
Use the creating/coordinating session for archival; if this session lacks that
ownership, report archival as blocked rather than trying another route.

Release the slot after cleanup. Start a replacement only if continuous backfill
is authorized, capacity and an eligible issue remain, and the deadline has not
expired. Do not expand a fixed batch. At the deadline, stop new assignments
and follow the recorded policy for existing PRs; do not invent cancellation,
indefinite polling or schedules.

On each wake or status request, check live state and fix authorized blockers.
Report counts by state and specific blockers, not routine wait notifications.
Do not use `ask_user` just to report waiting or call a coordinator's answer a
new user decision.

For handoff, give scope and counts before/after; XML/Docs, byte/API preservation
and test results; session-storage paths for cache, both reports and sources;
PR/head and remaining review, merge, closure or archival steps.

## Test the skill safely

Use [evals.json](evals/evals.json) with mocked/read-only inputs. No GitHub writes,
session changes, imports, merges, schedules or campaigns. Keep results in
session storage. These check decisions, not real protection or automatic skill
selection. Report only tests actually run.
