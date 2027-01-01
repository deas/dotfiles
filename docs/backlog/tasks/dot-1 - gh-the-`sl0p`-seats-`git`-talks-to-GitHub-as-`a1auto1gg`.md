---
id: DOT-1
title: 'gh: the `sl0p` seat''s `git` talks to GitHub as `a1auto1gg`'
status: needs-human
assignee:
  - '@claude'
created_date: '2027-01-01T12:14:01Z'
updated_date: '2027-01-01T12:14:02Z'
field_updated_at:
  content: '2027-01-01T12:14:02.015Z'
labels:
  - gh
dependencies: []
priority: medium
type: task
ordinal: 1000
workflow_history:
  - at: '2027-01-01T12:14:01Z'
    status: needs-human
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
- The grant is a collaborator role with a ruleset on the main branch, not a
  fork, so the fork instructions are dropped. The hand-back rule is in
  `AGENTS.md`, "Lanes".
- `tag-user-sl0p/ssh/config.d/github` pins the seat's key for github.com.
  Its header has the one command that uses the operator's forwarded key.
- Tried 2026-12-25 from a Lane, with a throwaway key in an agent standing in
  for the operator's: without the entry ssh offered that key first, with it
  only the seat's, and with `-o IdentitiesOnly=no` the other one first again.
  A push to `master` with the seat's key was refused, a new branch taken.

**Observable check (`node`, `sl0p`, after `just rcm-sync`), left for the human:** with the operator's key forwarded, `ssh -T git@github.com` answers `a1auto1gg`, and `ssh -o IdentitiesOnly=no -T git@github.com` answers `deas`.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 With the operator's key forwarded, `ssh -T git@github.com` answers `a1auto1gg`
- [ ] #2 `ssh -o IdentitiesOnly=no -T git@github.com` answers `deas`
<!-- AC:END -->

## Questions & answers

<!-- SECTION:QUESTIONS:BEGIN -->
### Q1

Asked 2027-01-01T12:14:02Z by @claude

> On node, as `sl0p`, after `just rcm-sync` and with your key forwarded: does `ssh -T git@github.com` answer `a1auto1gg`, and `ssh -o IdentitiesOnly=no -T git@github.com` answer `deas`? If both do, this is finished.
<!-- SECTION:QUESTIONS:END -->
