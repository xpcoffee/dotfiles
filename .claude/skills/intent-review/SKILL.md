---
name: intent-review
description: Review a pull request against what the change is meant to achieve and what breaks if it is wrong, instead of line by line. Establishes the intent (in the user's words) and the risk first, traces every path into the changed behaviour, and reports gaps as compact, high-level feedback where each gap and each recommendation carries a visual example. Also re-reviews a PR after the author pushes fixes. Trigger on "review PR <n> against the intent", "does this PR match the intent", "check the intent again", "intent review", "risk-based review of <PR link>".
---

# Intent review

A line-by-line review asks "is this code correct?". An intent review asks "does this change make the system behave the way we mean it to, everywhere that behaviour is reachable?". Most real gaps are not bugs in the diff. They are places the diff did not reach: a second entry point, a step that still trusts the old assumption, a field the backend does not send yet, a test that feeds the function values the real screen never provides.

The review has five phases. Phases 1 and 2 set what "good" means; phases 3 and 4 measure against it; phase 5 writes it for the person who has to act.

```
1 Intent ──► 2 Risk ──► 3 Trace ──► 4 Verify ──► 5 Write
 (what we      (what       (every path   (each claim    (compact,
  mean)         breaks)     into it)      checked)       visual)
```

## Phase 1: Establish the intent

The intent is a statement of behaviour, not of code. It names the invariant the change should make true. Example from a booking-checkout routing review:

> A support agent can always resume a booking and finish its missing checkout steps, even if the booking's status was set wrongly later. Routing follows what actually happened to the booking, not what its status says.

1. Read the PR description, the linked work item (ADO via the Azure DevOps MCP, GitHub issues via `gh`), and the commit messages.
2. If the user stated the intent, use their words. If they did not, draft one from the sources and confirm it with the user in one question before going further. A review against the wrong intent is wasted.
3. Write the intent down in one or two sentences. Every later finding must trace back to it. A finding that does not is out of scope: drop it, or list it under "outside this review" in one line.

## Phase 2: Establish the risk

Risk sets the depth. Answer briefly, for yourself:

- **Who is harmed if the intent is not met?** Customer, venue staff, support agent, data in the analytics warehouse, another team's component.
- **How?** Wrong order data, a step skipped (terms, identity, payment check), data attached to the wrong person, a blocked workflow, a cosmetic glitch.
- **How reversible?** A wrong screen the support agent can back out of is low. A ticket landing on the wrong customer is high.
- **How wide?** Every booking, one promotion, one venue configuration.

Then decide where to spend effort. High-risk paths get traced to the real entry point and checked across component boundaries. Low-risk paths get a read. Say which is which in the report, so the reader knows what was not examined.

## Phase 3: Trace every path into the behaviour

Fetch the PR head locally so you can read whole files, not just hunks:

```bash
gh pr view <n> --json title,body,headRefName,headRefOid,files,commits,comments,reviews
gh api repos/<owner>/<repo>/pulls/<n>/comments --jq '.[]|"\(.user.login) \(.path):\(.line) \(.body)"'
# Fetch by GitHub URL: some local clones still have the old Azure DevOps remote as origin.
git fetch -q https://github.com/<owner>/<repo>.git pull/<n>/head:pr-<n> -f
gh pr diff <n> > <scratchpad>/pr<n>.diff
git show pr-<n>:<path>            # read files at the PR head
git grep -n "<symbol>" pr-<n> -- src
```

`gh pr view --json comments` returns only the top-level conversation. Inline review threads (from people and from bots such as Copilot) come only from the `pulls/<n>/comments` call, and approvals or change requests only from `reviews`. Read all three before tracing.

**If the PR already has review feedback** (an earlier intent review, or other reviewers' threads), this is a re-review even if the user did not say so: follow "Re-review after the author updates" below and report the status of each earlier point.

Then, for the behaviour the intent names:

1. **Find every entry point.** Grep for the callers of the changed function and for the old assumption itself (for example every `status === Ongoing`). The diff usually fixes one caller; the gap is in another.
2. **Walk each path end to end** for the scenarios the intent cares about. Build a small table of scenario × path and fill in where each one lands today.
3. **Look for the old assumption surviving.** Steps next to the fixed one often encode the same assumption (a sibling step still branching on status).
4. **Check what the path is fed.** A pure function can be right while its caller passes it empty or default data for the new scenario (a query `enabled` only for the old case). Unit tests that pass values in directly will not catch this.
5. **Look for side doors.** Banners, buttons, deep links and "quick actions" that jump to the end of a flow skip the steps the flow is meant to enforce.
6. **Follow a value that can be absent by design.** When a value legitimately has no answer for some inputs (no referring agent for a booking that did not come through an agent), walk each consumer with that input: what is offered to the user, what validation or readiness says, what the user can do about it, the wording they see, and what the logs record. The change usually handles the absence where it is produced and nowhere else. Example from a confirmation-email review:

   ```
   direct booking, intro "…arranged by [AgentName]."
     template offered?  yes, templates match by type and region only
     readiness          token missing, ready-to-send refused
     user can           only delete the phrase
     logs               nothing for this case
   ```

Run the searches yourself when they fit in a handful of greps across one or two repos. Delegate to an `Explore` agent with a narrow brief when a sweep spans three or more repos or needs more than about fifteen files read, and keep the conclusion, not the dumps.

## Phase 4: Verify every claim

Each finding must be one of: confirmed in code, confirmed by running something, or explicitly marked "not confirmed". In particular:

- **Cross-component claims.** If the change depends on the backend accepting a call or sending a field, read the backend (`~/code/work/<Repo>/master`, `git fetch`, `git grep origin/master`). If it depends on a shared library mapping a field, check the mapping.
- **Claims that something is absent** ("the backend does not send this field yet"). Search the default branch for every spelling the name could take (PascalCase, camelCase, snake_case, the DTO and the model), and search open PRs for it (`gh pr list --search <name>`). Report it as "not found on master" plus where you looked, never as "does not exist".
- **Return values at the edges.** Check what helpers return for empty input (`false`, `undefined`, `[]`) before describing what the caller receives. Getting this wrong undermines the whole finding.
- **Tests.** Note whether the tests exercise the real entry point or only the inner function.

## Phase 5: Write the feedback

Run `writing-style:output-brief` before drafting. The reader is usually the PR author: they know the code better than you, and they have not seen your session. Write for that reader.

### Shape

The review is the header plus the comments you would post. The gaps appear once, as comment previews; there is no separate gap write-up and no preamble before the verdict.

```
[verdict: one or two sentences, does it meet the intent]
Intent, as understood: one or two sentences, with where it came from
  (the user, the PR description, the work item) and whether the user confirmed it
What holds: two to four bullets, each a path or claim checked and found right
Risk: who is harmed if the intent is missed, how, how reversible,
  and so how deep the trace went
[earlier points: table of point | fixed / partly fixed / open | evidence,
 only when the PR has earlier review feedback]

Comment 1  file:line it sits on (and the real line, if anchored off the diff)
           the comment rendered as it would show on GitHub
Comment 2  ...
Not drafted: one line per gap another reviewer already raised

Outside this PR: one line each
Not confirmed:   one line each
How to post:     one line ("post 1", "post both")
```

Render each preview as a Markdown blockquote, not a code fence, so the reader sees the label, inline code and visual as the author will. Put the comment's visual in a fenced block inside the blockquote, in its plain-text form, because the terminal does not render Mermaid.

### Rules

- **High level first.** Lead each comment with the behaviour ("a group booking marked Confirmed before payment skips the payment screens"), not the mechanism. Put function names and line numbers after, as a pointer.
- **Compact.** One short paragraph or a few bullets per comment. Aim for the whole review to fit on one screen.
- **Every gap and every recommendation carries at least one visual example.** A visual that just restates the sentence does not count: it must show a concrete scenario, path, or value. Pick the form by the kind of gap:

  | Kind of gap                                      | Visual                         |
  | ------------------------------------------------ | ------------------------------ |
  | A flow takes the wrong path or skips a step      | Path today vs intended         |
  | Several states or inputs behave differently      | Scenario table                 |
  | The logic is right but its caller feeds it wrong data | Data reaching a function  |
  | Ordering, timing or caching across components    | Sequence across components     |
  | Any recommendation for a code change             | Suggested change as a diff     |

- **At most four comments for gaps.** If there are more, draft comments for the four highest-risk gaps and put the rest in one PR-level comment with a scenario table, which counts as their visual. "Outside this PR" and "not confirmed" items get one line each and no visual.
- **Length.** Aim for about 300 words of prose across the header and the comments, not counting the visuals.
- **Rank by risk**, not by the order found. Minor items go last, marked minor.
- **Match emphasis to the fact.** No "critical", "serious", "major" unless the risk phase supports it; give the scenario instead.
- **State what you did not check.** One line.

### Visual catalogue

GitHub renders Mermaid and Markdown tables; the terminal does not render Mermaid, so in the terminal use the plain-text forms.

**Path today vs intended** (best for routing and flow gaps):

```
Confirmed group booking, never assigned a seat
  today:    identity → terms → assign-seat                      (payment skipped)
  intended: basket → identity → terms → payment confirm → assign-seat
```

**Scenario table** (best when several states behave differently):

| Booking state                | Lands on today   | Should land on     |
| ---------------------------- | ---------------- | ------------------ |
| Confirmed, never seated      | assign-seat      | assign-seat ✓      |
| Confirmed, unseated after transfer | transfer flow | assign-seat ✗ |
| Completed, tickets unsent    | receipt          | open question      |

**Data reaching a function** (best for "right logic, wrong input" gaps):

```
SelectActiveBooking ──(payments: not loaded for Confirmed)──► nextStepUrl
                       hasProviderManagedPayments = false
                       isEveryPaymentSettled      = false
                    ──► routes as "payment not done, no provider" → plain receipt
```

**Suggested change as a diff** (best for recommendations):

```diff
- options: { enabled: isReserved && isGroupBooking },
+ options: { enabled: needsTerms && isGroupBooking },
```

**Sequence across components** (best for timing and cross-service gaps; Mermaid on GitHub):

```mermaid
sequenceDiagram
  AssignSeat->>Backend: end checkout (clears holdExpiresAt)
  Backend-->>AssignSeat: job complete
  AssignSeat->>TicketScreen: navigate (cached booking, timestamp empty)
  Note over TicketScreen: banner shows until the booking refetches
```

## Presenting and posting

1. Show the review to the user in the terminal in the shape above: each gap is already its own PR comment in the format below (introduce the intent, drop session context), with the file and line it would sit on. Post only when the user asks.
2. Draft comments only for points no other reviewer has raised. A gap a person or a bot such as Copilot already has a thread on is covered there: report its status in the review, and say in one line which drafts you left out for that reason.
3. Comments to another person start with `[rickbot]` and are worded as from an agent, never first person.

### Shareable comment format

Each comment carries a [semantic review](https://www.m31coding.com/blog/semantic-reviews.html) label, so the author knows what is expected of them before reading the rest. Pick the label by what you expect, not by how much you have to say:

| Label | Use when the author is expected to |
| --- | --- |
| **Remark:** | do nothing (for example, what you checked and found holds) |
| **Question:** | answer an honest question; never a leading one |
| **Hint:** | nothing now, but it may help later |
| **Suggestion:** | consider it; accepting it is their call |
| **Important:** | change it, or discuss if they disagree |
| **Crucial:** | change it before merge, because it would cause harm |

Write the body in this order: the problem, then the reason for it, then the recommendation on a new line opening with `Proposal:`. Put a visual between the reason and the proposal where the gap needs one. A Question puts the question before its Proposal. A Remark has no Proposal.

```markdown
[rickbot] **Important:** The approver chooses Approve without seeing what the first reviewer flagged. Reopen hides the signed-off card, the note starts empty, and the version history has no comments:

    Approver B presses Reopen
      shown today:  findings · Approve / Send back · empty note
      should show:  findings · Review note (read-only) · Approve / Send back · empty note

Proposal: in reopen mode, show the first review's comment read-only, above the approver's note.
```

Post a gap that sits on a line as an inline comment, and a question about the PR as a whole or a Remark as a PR-level comment.
4. **PR-level comment:** write the body to a scratchpad file, then `gh pr comment <n> --body-file <file>`.
5. **Inline comment:** GitHub only accepts lines inside a diff hunk. Check the hunks first, and if the line you mean is outside them, anchor on the nearest changed line and name the real line in the text:

   ```bash
   gh pr diff <n> | awk '/^diff --git/{f=$0} f ~ /<file>/ && /^@@/'
   jq -n --rawfile body <file> \
     '{body:$body,commit_id:"<head sha>",path:"<path>",start_line:<a>,line:<b>,side:"RIGHT",start_side:"RIGHT"}' \
     | gh api repos/<owner>/<repo>/pulls/<n>/comments --input - --jq .html_url
   ```

6. Report the comment URL back to the user. If you find after posting that a claim in it was wrong, say so straight away and offer a correction.

## Re-review after the author updates

When the user says the author pushed changes:

1. Fetch the new commits and the replies (`gh pr view --json commits,comments` and `gh api repos/<o>/<r>/pulls/<n>/comments`), including bot reviewers such as Copilot.
2. Map each earlier gap to **fixed**, **partly fixed**, or **open**, with one line of evidence each. Respect the scope the user already set (gaps they said can wait stay out).
3. For each fix, re-run phase 3 step 4: a fix in the inner function is only partial if the real entry point still feeds it the old data.
4. Check new review comments from others against the intent; adopt the ones that bear on it.
5. Report in the same shape: the header with the earlier-points table, then a comment preview for anything still open or partly fixed, drafted as a reply on its existing thread.

## Wrap-up

Skip this section on a read-only or trial run.

- If the review surfaced a lesson worth keeping (a recurring kind of gap, a check that caught it), record it in a journal entry in the notes repo, per the user's CLAUDE.md.
- If the same kind of gap shows up across reviews, suggest adding it to phase 3 of this skill.
