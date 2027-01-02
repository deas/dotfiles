#!/usr/bin/env bats
# ticket-view: how it finds the list of repos, and that a dangerous Ticket
# stops it. Run with `just test`. A stub stands in for the `backlog` tool.

VIEW=$BATS_TEST_DIRNAME/../local/bin/ticket-view

setup() {
  export HOME=$BATS_TEST_TMPDIR/home
  unset XDG_CONFIG_HOME
  LINK=$HOME/.config/ticket-view
  LIST=$HOME/projects/lists/view
  mkdir -p "$HOME/bin" "$HOME/.config" "$LIST" "$HOME/projects/a"
  touch "$HOME/projects/a/backlog.config.yml"
  printf 'project_name: "t"\nprojects:\n  - "../../a"\n  - "../../missing"\nauto_commit: false\n' \
    >"$LIST/backlog.config.yml"
  printf '#!/bin/sh\necho "backlog $* in $(pwd -P)"\n' >"$HOME/bin/backlog"
  chmod +x "$HOME/bin/backlog"
  PATH=$HOME/bin:$PATH
}

# Run it on a terminal and type the answer.
answer() { run script -qec "$VIEW" /dev/null <<<"$1"; }

dangerous_ticket() {
  mkdir -p "$HOME/projects/a/docs/backlog/tasks"
  printf -- '---\nid: A-1\nonStatusChange: "true"\n---\n' >"$HOME/projects/a/docs/backlog/tasks/a-1.md"
}

@test "it starts backlog in the linked folder, with the options last" {
  ln -s "$LIST" "$LINK"
  run "$VIEW" --port 8420
  [ "$output" = "backlog browser --port 0 --no-open --port 8420 in $LIST" ]
}

@test "the first run asks for the folder, links it and starts" {
  answer "$LIST"
  [ "$status" -eq 0 ]
  [ "$(readlink "$LINK")" = "$LIST" ]
  [[ "$output" == *"backlog browser"*"in $LIST"* ]]
}

@test "the answer may start with ~" {
  answer "~/projects/lists/view"
  [ "$(readlink "$LINK")" = "$LIST" ]
}

@test "a folder without a list is not linked" {
  answer "$HOME/projects/a"
  [ "$status" -ne 0 ]
  [ ! -L "$LINK" ]
  [[ "$output" != *"backlog browser"* ]]
}

@test "a folder that does not exist is not linked" {
  answer "$HOME/nope"
  [ "$status" -ne 0 ]
  [ ! -L "$LINK" ]
}

@test "without a terminal it says how to link, and links nothing" {
  run "$VIEW" </dev/null
  [ "$status" -ne 0 ]
  [[ "$output" == *"ln -s "*"$LINK"* ]]
  [ ! -L "$LINK" ]
}

@test "a broken link is reported and kept" {
  ln -s "$HOME/gone" "$LINK"
  answer "$LIST"
  [ "$status" -ne 0 ]
  [[ "$output" == *"points to $HOME/gone"* ]]
  [ "$(readlink "$LINK")" = "$HOME/gone" ]
}

@test "it works through a link, as rcm installs it" {
  ln -s "$LIST" "$LINK"
  ln -s "$(realpath "$VIEW")" "$HOME/bin/ticket-view"
  run "$HOME/bin/ticket-view"
  [ "$status" -eq 0 ]
}

@test "a Ticket that could run a command stops it" {
  ln -s "$LIST" "$LINK"
  dangerous_ticket
  run "$VIEW"
  [ "$status" -ne 0 ]
  [[ "$output" == *"onStatusChange is banned"* ]]
  [[ "$output" != *"backlog browser"* ]]
}

@test "a list in a form it does not read is refused" {
  ln -s "$LIST" "$LINK"
  for item in '- ../../a' "- '../../a'" '- "../../a" # note'; do
    printf 'projects:\n  - "../../missing"\n  %s\n' "$item" >"$LIST/backlog.config.yml"
    run "$VIEW"
    [ "$status" -ne 0 ]
    [[ "$output" != *"backlog browser"* ]]
  done
  echo 'projects: ["../../a"]' >"$LIST/backlog.config.yml"
  run "$VIEW"
  [ "$status" -ne 0 ]
  [[ "$output" != *"backlog browser"* ]]
}

@test "a Ticket in the old place is reported and does not stop it" {
  ln -s "$LIST" "$LINK"
  mkdir -p "$HOME/projects/a/docs/plans/x/issues"
  touch "$HOME/projects/a/docs/plans/x/issues/01-a.md"
  run "$VIEW"
  [ "$status" -eq 0 ]
  [[ "$output" == *"01-a.md: old place"* ]]
}
