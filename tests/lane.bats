#!/usr/bin/env bats
# lane: create and remove Lanes against throwaway fixture repos.
# Run with `just test`. Nothing here touches ~/projects or your git config.

bats_require_minimum_version 1.5.0

LANE=$BATS_TEST_DIRNAME/../local/bin/lane

setup() {
  export LANE_PROJECTS=$BATS_TEST_TMPDIR/projects
  export LANE_ROOT=$LANE_PROJECTS/.agents/worktrees
  # Isolate git from the user's config, hooks and templates.
  export GIT_CONFIG_NOSYSTEM=1
  export GIT_CONFIG_GLOBAL=$BATS_TEST_TMPDIR/gitconfig
  git config --global user.name lane-test
  git config --global user.email lane-test@example.invalid
  git config --global init.defaultBranch main
  mkdir -p "$LANE_PROJECTS"
}

# A Main checkout named <name> whose lane-setup / lane-teardown leave marks.
# $2 picks the tool: just (default), make, or none.
fixture() {
  local name=$1 tool=${2:-just} dir=$LANE_PROJECTS/$1
  git init --quiet "$dir"
  printf '.setup-ran\n' >"$dir/.gitignore"
  case $tool in
    just)
      cat >"$dir/justfile" <<EOF
lane-setup:
    touch .setup-ran
lane-teardown:
    touch $BATS_TEST_TMPDIR/teardown-ran
EOF
      ;;
    make)
      printf 'lane-setup:\n\ttouch .setup-ran\nlane-teardown:\n\ttouch %s/teardown-ran\n' \
        "$BATS_TEST_TMPDIR" >"$dir/Makefile"
      ;;
    none) : ;;
  esac
  git -C "$dir" add -A
  git -C "$dir" commit --quiet -m init
}

@test "new creates the Lane under the root on feature-<lane> and prints its path last" {
  fixture demo
  run --separate-stderr "$LANE" new demo x
  [ "$status" -eq 0 ]
  [ "${lines[-1]}" = "$LANE_ROOT/demo/x" ]
  [ "$(git -C "$LANE_ROOT/demo/x" branch --show-current)" = feature-x ]
}

@test "new branches from the main branch, not from what the Main checkout has checked out" {
  fixture demo
  git -C "$LANE_PROJECTS/demo" switch --quiet -c other
  git -C "$LANE_PROJECTS/demo" commit --quiet --allow-empty -m other
  run "$LANE" new demo x
  [ "$status" -eq 0 ]
  [ "$(git -C "$LANE_ROOT/demo/x" rev-parse HEAD)" = "$(git -C "$LANE_PROJECTS/demo" rev-parse main)" ]
}

@test "new runs the repo's just lane-setup inside the Lane only" {
  fixture demo just
  run "$LANE" new demo x
  [ "$status" -eq 0 ]
  [ -e "$LANE_ROOT/demo/x/.setup-ran" ]
  [ ! -e "$LANE_PROJECTS/demo/.setup-ran" ]
}

@test "new runs a Makefile lane-setup" {
  fixture demo make
  run "$LANE" new demo x
  [ "$status" -eq 0 ]
  [ -e "$LANE_ROOT/demo/x/.setup-ran" ]
}

@test "new works for a repo without lane-setup, and says so" {
  fixture demo none
  run --separate-stderr "$LANE" new demo x
  [ "$status" -eq 0 ]
  [ "$output" = "$LANE_ROOT/demo/x" ]
  [[ $stderr == *"no lane-setup"* ]]
}

@test "new accepts a path to a Main checkout outside the projects dir" {
  fixture demo none
  mv "$LANE_PROJECTS/demo" "$BATS_TEST_TMPDIR/elsewhere"
  run --separate-stderr "$LANE" new "$BATS_TEST_TMPDIR/elsewhere" x
  [ "$status" -eq 0 ]
  [ "$output" = "$LANE_ROOT/elsewhere/x" ]
}

@test "new refuses a bad name, an unknown repo, an existing Lane and a Lane as repo" {
  fixture demo none
  run "$LANE" new demo Bad_Name
  [ "$status" -ne 0 ]
  run "$LANE" new nosuch x
  [ "$status" -ne 0 ]
  run "$LANE" new demo x
  [ "$status" -eq 0 ]
  run "$LANE" new demo x
  [ "$status" -ne 0 ]
  [[ $output == *"already exists"* ]]
  run "$LANE" new "$LANE_ROOT/demo/x" y
  [ "$status" -ne 0 ]
  [[ $output == *"linked worktree"* ]]
}

@test "rm runs lane-teardown and removes the worktree, the branch and the empty repo dir" {
  fixture demo
  "$LANE" new demo x >/dev/null 2>&1
  run "$LANE" rm demo x
  [ "$status" -eq 0 ]
  [ -e "$BATS_TEST_TMPDIR/teardown-ran" ]
  [ ! -e "$LANE_ROOT/demo/x" ]
  [ ! -e "$LANE_ROOT/demo" ]
  ! git -C "$LANE_PROJECTS/demo" show-ref --verify --quiet refs/heads/feature-x
  [ "$(git -C "$LANE_PROJECTS/demo" worktree list | wc -l)" -eq 1 ]
}

@test "rm keeps a Lane with uncommitted changes, without tearing it down" {
  fixture demo
  "$LANE" new demo x >/dev/null 2>&1
  echo work >"$LANE_ROOT/demo/x/file"
  run "$LANE" rm demo x
  [ "$status" -ne 0 ]
  [[ $output == *"uncommitted"* ]]
  [ -e "$LANE_ROOT/demo/x/file" ]
  [ ! -e "$BATS_TEST_TMPDIR/teardown-ran" ]
}

@test "rm keeps a Lane whose branch is not merged into main" {
  fixture demo
  "$LANE" new demo x >/dev/null 2>&1
  git -C "$LANE_ROOT/demo/x" commit --quiet --allow-empty -m work
  run "$LANE" rm demo x
  [ "$status" -ne 0 ]
  [[ $output == *"not merged"* ]]
  [ -d "$LANE_ROOT/demo/x" ]
  git -C "$LANE_PROJECTS/demo" show-ref --verify --quiet refs/heads/feature-x
}

@test "rm removes a Lane once its branch is merged" {
  fixture demo none
  "$LANE" new demo x >/dev/null 2>&1
  git -C "$LANE_ROOT/demo/x" commit --quiet --allow-empty -m work
  git -C "$LANE_PROJECTS/demo" merge --quiet --ff-only feature-x
  run "$LANE" rm demo x
  [ "$status" -eq 0 ]
  [ ! -e "$LANE_ROOT/demo/x" ]
}

# Untracked, gitignored files in the Main checkout: two that .worktreeinclude
# lists (one nested), one it does not. Plus a tracked file it also matches.
include_fixture() {
  local dir=$LANE_PROJECTS/demo
  fixture demo none
  printf '.env\nsecrets/\nscratch.txt\nconfig.local\n' >>"$dir/.gitignore"
  printf '.env\nsecrets/\ntracked.conf\n' >"$dir/.worktreeinclude"
  echo tracked >"$dir/tracked.conf"
  git -C "$dir" add -A
  git -C "$dir" commit --quiet -m include
  echo main-env >"$dir/.env"
  mkdir -p "$dir/secrets/deep"
  echo key >"$dir/secrets/deep/key"
  echo scratch >"$dir/scratch.txt"
  echo changed-in-main >"$dir/tracked.conf"
}

@test "new copies the gitignored files .worktreeinclude lists, nested ones too" {
  include_fixture
  run "$LANE" new demo x
  [ "$status" -eq 0 ]
  [ "$(cat "$LANE_ROOT/demo/x/.env")" = main-env ]
  [ "$(cat "$LANE_ROOT/demo/x/secrets/deep/key")" = key ]
}

@test "the copies are plain files: editing one leaves the Main checkout alone" {
  include_fixture
  ln -s .env "$LANE_PROJECTS/demo/config.local"
  echo config.local >>"$LANE_PROJECTS/demo/.worktreeinclude"
  git -C "$LANE_PROJECTS/demo" commit --quiet -am "include config.local"
  run "$LANE" new demo x
  [ "$status" -eq 0 ]
  [ -f "$LANE_ROOT/demo/x/.env" ]
  [ ! -L "$LANE_ROOT/demo/x/.env" ]
  [ -f "$LANE_ROOT/demo/x/config.local" ]
  [ ! -L "$LANE_ROOT/demo/x/config.local" ]
  echo lane-env >"$LANE_ROOT/demo/x/.env"
  [ "$(cat "$LANE_PROJECTS/demo/.env")" = main-env ]
}

@test "new copies neither tracked files nor ignored files .worktreeinclude omits" {
  include_fixture
  run "$LANE" new demo x
  [ "$status" -eq 0 ]
  [ ! -e "$LANE_ROOT/demo/x/scratch.txt" ]
  [ "$(cat "$LANE_ROOT/demo/x/tracked.conf")" = tracked ]
  [ -z "$(git -C "$LANE_ROOT/demo/x" status --porcelain)" ]
}

@test "the copies are in place before lane-setup runs" {
  include_fixture
  printf 'lane-setup:\n    cp .env .setup-ran\n' >"$LANE_PROJECTS/demo/justfile"
  git -C "$LANE_PROJECTS/demo" add justfile
  git -C "$LANE_PROJECTS/demo" commit --quiet -m setup
  run "$LANE" new demo x
  [ "$status" -eq 0 ]
  [ "$(cat "$LANE_ROOT/demo/x/.setup-ran")" = main-env ]
}
