#!/usr/bin/env bats
# check-tickets: this repo's Tickets, and that a dangerous one is refused.
# Run with `just test`. Nothing here runs the `backlog` tool.

CHECK=$BATS_TEST_DIRNAME/check-tickets

setup() {
  mkdir -p "$BATS_TEST_TMPDIR/docs/backlog/tasks"
  TICKET=$BATS_TEST_TMPDIR/docs/backlog/tasks/dot-1.md
}

@test "this repo's Tickets are accepted" {
  run "$CHECK"
  [ "$status" -eq 0 ]
}

@test "a plain Ticket is accepted" {
  printf -- '---\nid: DOT-1\n---\nonStatusChange: in the text is fine\n' >"$TICKET"
  run "$CHECK" "$BATS_TEST_TMPDIR"
  [ "$status" -eq 0 ]
}

@test "a Ticket with onStatusChange is refused" {
  printf -- '---\nid: DOT-1\nonStatusChange: "true"\n---\n' >"$TICKET"
  run "$CHECK" "$BATS_TEST_TMPDIR"
  [ "$status" -eq 1 ]
}

@test "a Ticket in the old place is reported" {
  mkdir -p "$BATS_TEST_TMPDIR/docs/plans/x/issues"
  touch "$BATS_TEST_TMPDIR/backlog.config.yml" "$BATS_TEST_TMPDIR/docs/plans/x/issues/01-a.md"
  run "$CHECK" "$BATS_TEST_TMPDIR"
  [ "$status" -eq 2 ]
}
