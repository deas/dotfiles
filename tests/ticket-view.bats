#!/usr/bin/env bats
# ticket-view: which checkouts it shows, and that a dangerous Ticket stops it.
# Run with `just test`. A stub stands in for the `backlog` tool.

VIEW=$BATS_TEST_DIRNAME/../local/bin/ticket-view

setup() {
  export HOME=$BATS_TEST_TMPDIR/home
  unset XDG_STATE_HOME
  CONFIG=$HOME/.local/state/ticket-view/backlog.config.yml
  mkdir -p "$HOME/bin" "$HOME/dotfiles" "$HOME/projects/"{a,b,plain}
  touch "$HOME/dotfiles/backlog.config.yml" "$HOME/projects/"{a,b}/backlog.config.yml
  printf '#!/bin/sh\necho "backlog $* in $PWD"\n' >"$HOME/bin/backlog"
  chmod +x "$HOME/bin/backlog"
  PATH=$HOME/bin:$PATH
}

# The paths are relative because Backlog.md 2.1.1 refuses absolute ones.
@test "the view lists dotfiles and the converted projects, and no others" {
  run "$VIEW"
  [ "$status" -eq 0 ]
  [ "$(grep '^  - ' "$CONFIG")" = '  - "../../../dotfiles"
  - "../../../projects/a"
  - "../../../projects/b"' ]
}

@test "options go to backlog browser, after the default port" {
  run "$VIEW" --port 8420
  [ "$output" = "backlog browser --port 0 --no-open --port 8420 in $HOME/.local/state/ticket-view" ]
}

@test "it works through a link, as rcm installs it" {
  ln -s "$(realpath "$VIEW")" "$HOME/bin/ticket-view"
  run "$HOME/bin/ticket-view"
  [ "$status" -eq 0 ]
}

@test "a Ticket that could run a command stops it" {
  mkdir -p "$HOME/projects/a/docs/backlog/tasks"
  printf -- '---\nid: A-1\nonStatusChange: "true"\n---\n' >"$HOME/projects/a/docs/backlog/tasks/a-1.md"
  run "$VIEW"
  [ "$status" -ne 0 ]
  [[ "$output" != *"backlog browser"* ]]
}

@test "a Ticket in the old place is reported and does not stop it" {
  mkdir -p "$HOME/projects/a/docs/plans/x/issues"
  touch "$HOME/projects/a/docs/plans/x/issues/01-a.md"
  run "$VIEW"
  [ "$status" -eq 0 ]
  [[ "$output" == *"01-a.md: old place"* ]]
}

@test "it says so when there is nothing to show" {
  rm "$HOME/dotfiles/backlog.config.yml" "$HOME/projects/"{a,b}/backlog.config.yml
  run "$VIEW"
  [ "$status" -eq 1 ]
  [[ "$output" == *"no backlog.config.yml"* ]]
}
