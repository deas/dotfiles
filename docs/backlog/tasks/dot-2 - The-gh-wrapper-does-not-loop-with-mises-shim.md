---
id: DOT-2
title: The gh wrapper does not loop with mise's shim
status: done
assignee:
  - '@claude'
created_date: '2027-01-01T12:46:50Z'
updated_date: '2027-01-01T12:51:47Z'
field_updated_at:
  status: '2027-01-01T12:51:47.799Z'
  content: '2027-01-01T12:46:51.197Z'
labels: []
dependencies: []
references:
  - https://github.com/deas/dotfiles/compare/master...feature-gh-skip-mise-shim
type: bug
ordinal: 2000
workflow_history:
  - at: '2027-01-01T12:46:51Z'
    status: claimed
  - at: '2027-01-01T12:46:51Z'
    author: '@claude'
    from: claimed
    status: in-review
    checked: {ac: [1, 2, 3]}
  - at: '2027-01-01T12:51:47Z'
    from: in-review
    status: done
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
When mise has installed a `gh` for some repo, its shim is on the PATH. Anywhere else `gh` then fails with "shim fallback recursion": the wrapper `local/bin/gh` runs the shim, and the shim finds the wrapper.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 In a directory without a gh version the wrapper runs the next gh on the PATH
- [x] #2 In a directory that pins a gh, the wrapper runs that one
- [x] #3 The token of the seat is still passed on
<!-- AC:END -->

## Comments

<!-- COMMENTS:BEGIN -->
author: @claude
created: 2027-01-01T12:46:51Z

---

The wrapper asks `mise which gh` instead of running the shim. `tests/gh.bats`: 4 pass; 2 of them fail on the old wrapper. With the real mise and a throwaway shim directory the old wrapper fails and the new one prints the version. That a pinned gh is picked up was checked with stubs only.

---
<!-- COMMENTS:END -->
