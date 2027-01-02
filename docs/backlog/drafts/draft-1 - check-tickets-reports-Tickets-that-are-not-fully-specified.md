---
id: DRAFT-1
title: check-tickets reports Tickets that are not fully specified
status: Draft
assignee: []
created_date: '2027-01-02T16:56:46Z'
updated_date: '2027-01-02T16:56:57Z'
labels: []
dependencies: []
references:
  - tests/check-tickets
  - local/bin/ticket-view
  - docs/agents/issue-tracker.md
type: feature
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
`backlog` 2.1.1 checks fields when it writes them: it refuses an unknown status, type, milestone or dependency, and `done` with unticked criteria. Tried 2027-01-02 in a throwaway project, it accepts a `ready-for-agent` Ticket without description or criteria, and a `--ref` to a file that does not exist. `backlog doctor` does not notice a status that was edited into the file by hand. Its help and config show no option for required fields or rules of our own.

`tests/check-tickets` only looks for `onStatusChange`, unusual front matter and Tickets in the old place. Extend it to report Tickets that break the rules in `docs/agents/issue-tracker.md`.

- Only open Tickets (`docs/backlog/tasks/`) are checked. Drafts may be rough, and finished or dropped ones stay as they are.
- `ticket-view` runs this script before it starts and goes on only after exit 0 or 2. An incomplete Ticket must not stop the view, so it must not exit 1, which stays for a Ticket that could run a command.
- Whether a criterion is really checkable is left to the reader.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A Ticket whose status is not in the `statuses` of `backlog.config.yml` is reported
- [ ] #2 A `ready-for-agent` Ticket without a description, or without an acceptance criterion, is reported
- [ ] #3 A reference to a path in this repo that does not exist is reported; a URL is not looked up
- [ ] #4 An `in-review` Ticket without a reference is reported
- [ ] #5 A `needs-human` Ticket without an open question is reported
- [ ] #6 A rough draft and a finished Ticket are not reported
- [ ] #7 `ticket-view` still starts when a Ticket is only incomplete, and still refuses one with `onStatusChange`
- [ ] #8 Each rule has a test in `tests/check-tickets.bats` that fails without it, and `just test` shows no new failures
- [ ] #9 The loop in `docs/agents/issue-tracker.md` says to run `tests/check-tickets` and `backlog doctor` before committing a Ticket
<!-- AC:END -->
