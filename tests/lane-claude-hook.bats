#!/usr/bin/env bats
# lane-claude-hook: feed Claude Code's WorktreeCreate and WorktreeRemove
# payloads to the adapter against throwaway fixture repos. Run with
# `just test`. Nothing here touches ~/projects, ~/.claude or your git config.

bats_require_minimum_version 1.5.0

HOOK=$BATS_TEST_DIRNAME/../local/bin/lane-claude-hook

setup() {
  export LANE_PROJECTS=$BATS_TEST_TMPDIR/projects
  export LANE_ROOT=$LANE_PROJECTS/.agents/worktrees
  export GIT_CONFIG_NOSYSTEM=1
  export GIT_CONFIG_GLOBAL=$BATS_TEST_TMPDIR/gitconfig
  git config --global user.name lane-test
  git config --global user.email lane-test@example.invalid
  git config --global init.defaultBranch main
  mkdir -p "$LANE_PROJECTS"
  MAIN=$LANE_PROJECTS/demo
  git init --quiet "$MAIN"
  printf '.env\n' >"$MAIN/.gitignore"
  printf '.env\n' >"$MAIN/.worktreeinclude"
  git -C "$MAIN" add -A
  git -C "$MAIN" commit --quiet -m init
  echo main-env >"$MAIN/.env"
}

create() { jq -n --arg n "$1" --arg c "$2" '{hook_event_name: "WorktreeCreate", session_id: "s", cwd: $c, name: $n}'; }
remove() { jq -n --arg p "$1" '{hook_event_name: "WorktreeRemove", session_id: "s", cwd: "/", worktree_path: $p}'; }

@test "create makes a Lane, prints only its path, and copies .worktreeinclude files" {
  run --separate-stderr "$HOOK" create <<<"$(create x "$MAIN")"
  [ "$status" -eq 0 ]
  [ "$output" = "$LANE_ROOT/demo/x" ]
  [ "$(git -C "$output" branch --show-current)" = feature-x ]
  [ "$(cat "$output/.env")" = main-env ]
}

@test "create from inside a Lane makes a sibling Lane of the same repo" {
  "$HOOK" create <<<"$(create x "$MAIN")"
  mkdir -p "$LANE_ROOT/demo/x/sub"
  run --separate-stderr "$HOOK" create <<<"$(create y "$LANE_ROOT/demo/x/sub")"
  [ "$status" -eq 0 ]
  [ "$output" = "$LANE_ROOT/demo/y" ]
}

@test "create turns a free-form name into a Lane name" {
  run --separate-stderr "$HOOK" create <<<"$(create "Bold_Oak/A3f2" "$MAIN")"
  [ "$status" -eq 0 ]
  [ "$output" = "$LANE_ROOT/demo/bold-oak-a3f2" ]
}

@test "create fails outside a git checkout, so Claude Code makes no worktree" {
  run --separate-stderr "$HOOK" create <<<"$(create x "$BATS_TEST_TMPDIR")"
  [ "$status" -ne 0 ]
  [ -z "$output" ]
}

@test "remove tears down a clean, merged Lane with its branch" {
  "$HOOK" create <<<"$(create x "$MAIN")"
  run "$HOOK" remove <<<"$(remove "$LANE_ROOT/demo/x")"
  [ "$status" -eq 0 ]
  [ ! -e "$LANE_ROOT/demo/x" ]
  ! git -C "$MAIN" show-ref --verify --quiet refs/heads/feature-x
}

@test "remove keeps a Lane with uncommitted changes and exits non-zero" {
  "$HOOK" create <<<"$(create x "$MAIN")"
  echo wip >"$LANE_ROOT/demo/x/wip.txt"
  run "$HOOK" remove <<<"$(remove "$LANE_ROOT/demo/x")"
  [ "$status" -ne 0 ]
  [[ $output == *"uncommitted changes; kept"* ]]
  [ -e "$LANE_ROOT/demo/x/wip.txt" ]
}

@test "remove keeps a Lane with unmerged commits and exits non-zero" {
  "$HOOK" create <<<"$(create x "$MAIN")"
  git -C "$LANE_ROOT/demo/x" commit --quiet --allow-empty -m work
  run "$HOOK" remove <<<"$(remove "$LANE_ROOT/demo/x")"
  [ "$status" -ne 0 ]
  [[ $output == *"not merged"* ]]
  [ -d "$LANE_ROOT/demo/x" ]
  git -C "$MAIN" show-ref --verify --quiet refs/heads/feature-x
}

@test "remove keeps a worktree that is not a Lane and exits non-zero" {
  git -C "$MAIN" worktree add --quiet -b other "$BATS_TEST_TMPDIR/elsewhere"
  run "$HOOK" remove <<<"$(remove "$BATS_TEST_TMPDIR/elsewhere")"
  [ "$status" -ne 0 ]
  [[ $output == *"not a Lane"* ]]
  [ -d "$BATS_TEST_TMPDIR/elsewhere" ]
}

@test "remove of a path that is already gone succeeds" {
  run "$HOOK" remove <<<"$(remove "$LANE_ROOT/demo/gone")"
  [ "$status" -eq 0 ]
}

@test "install registers both hooks, keeps other settings and mode, and is idempotent" {
  f=$BATS_TEST_TMPDIR/claude/settings.json
  mkdir -p "$(dirname "$f")"
  echo '{"model":"x","hooks":{"PreToolUse":[{"matcher":"^Bash$","hooks":[{"type":"command","command":"atuin"}]}]}}' >"$f"
  chmod 600 "$f"
  "$HOOK" install "$f"
  "$HOOK" install "$f"
  [ "$(jq -r .model "$f")" = x ]
  [ "$(jq '.hooks.PreToolUse | length' "$f")" -eq 1 ]
  [ "$(jq '.hooks.WorktreeCreate | length' "$f")" -eq 1 ]
  [ "$(jq '.hooks.WorktreeRemove | length' "$f")" -eq 1 ]
  [[ $(jq -r '.hooks.WorktreeCreate[0].hooks[0].command' "$f") == *"lane-claude-hook\" create" ]]
  [[ $(jq -r '.hooks.WorktreeRemove[0].hooks[0].command' "$f") == *"lane-claude-hook\" remove" ]]
  [ "$(stat -c %a "$f")" = 600 ]
}

@test "install creates a missing settings file" {
  f=$BATS_TEST_TMPDIR/new/settings.json
  "$HOOK" install "$f"
  [ "$(jq '.hooks.WorktreeCreate | length' "$f")" -eq 1 ]
}
