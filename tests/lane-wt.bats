#!/usr/bin/env bats
# lane setup / teardown, and Worktrunk (wt) driving Lanes through them with
# the config in config/worktrunk/config.toml. Runs against throwaway fixture
# repos under a throwaway HOME; the wt tests skip when wt is not installed.

bats_require_minimum_version 1.5.0

BIN=$BATS_TEST_DIRNAME/../local/bin
LANE=$BIN/lane
WT_CONFIG=$BATS_TEST_DIRNAME/../config/worktrunk/config.toml

setup() {
  # wt's config puts Lanes under ~/projects, so HOME is the fixture.
  export HOME=$BATS_TEST_TMPDIR/home
  export XDG_CONFIG_HOME=$HOME/.config
  export LANE_PROJECTS=$HOME/projects
  export LANE_ROOT=$LANE_PROJECTS/.agents/worktrees
  export GIT_CONFIG_NOSYSTEM=1
  export GIT_CONFIG_GLOBAL=$BATS_TEST_TMPDIR/gitconfig
  git config --global user.name lane-test
  git config --global user.email lane-test@example.invalid
  git config --global init.defaultBranch main
  mkdir -p "$LANE_PROJECTS" "$XDG_CONFIG_HOME/worktrunk"
  cp "$WT_CONFIG" "$XDG_CONFIG_HOME/worktrunk/config.toml"
  # The hooks call lane by name.
  export PATH=$BIN:$PATH
}

# A Main checkout <name> whose lane-setup records what it saw, and whose
# lane-teardown refuses while a file BLOCK is in the Lane.
fixture() {
  local dir=$LANE_PROJECTS/$1
  git init --quiet "$dir"
  printf '.setup-ran\nBLOCK\nsecret.env\n' >"$dir/.gitignore"
  printf 'secret.env\n' >"$dir/.worktreeinclude"
  cat >"$dir/justfile" <<EOF
lane-setup:
    cat secret.env > .setup-ran
lane-teardown:
    test ! -e BLOCK
    touch $BATS_TEST_TMPDIR/teardown-ran
EOF
  git -C "$dir" add -A
  git -C "$dir" commit --quiet -m init
  echo main-env >"$dir/secret.env"
}

# Give <name> a dev branch one commit ahead of main, named in its .lane.
dev_base() {
  local dir=$LANE_PROJECTS/$1
  printf '[lane]\n\tbase = dev\n' >"$dir/.lane"
  git -C "$dir" add .lane
  git -C "$dir" commit --quiet -m "lane base"
  git -C "$dir" branch dev
  git -C "$dir" switch --quiet dev
  git -C "$dir" commit --quiet --allow-empty -m "on dev"
  git -C "$dir" switch --quiet main
}

# A worktree at the Lane path made by git, as another tool would.
git_lane() {
  mkdir -p "$LANE_ROOT/$1"
  git -C "$LANE_PROJECTS/$1" worktree add --quiet -b "feature-$2" "$LANE_ROOT/$1/$2" "${3:-main}"
}

# A stand-in wt, so lane thinks wt is installed.
fake_wt() {
  mkdir -p "$BATS_TEST_TMPDIR/fakebin"
  printf '#!/bin/sh\nexit 0\n' >"$BATS_TEST_TMPDIR/fakebin/wt"
  chmod +x "$BATS_TEST_TMPDIR/fakebin/wt"
  export PATH=$BATS_TEST_TMPDIR/fakebin:$PATH
}

need_wt() {
  command -v wt >/dev/null || skip "wt is not installed"
}

# --- lane setup and teardown --------------------------------------------------

@test "setup copies the includes and runs lane-setup in a Lane another tool made" {
  fixture demo
  git_lane demo x
  run "$LANE" setup "$LANE_ROOT/demo/x"
  [ "$status" -eq 0 ]
  [ "$(cat "$LANE_ROOT/demo/x/.setup-ran")" = main-env ]
}

@test "setup and teardown default to the Lane holding the current directory" {
  fixture demo
  git_lane demo x
  mkdir "$LANE_ROOT/demo/x/sub"
  cd "$LANE_ROOT/demo/x/sub"
  run "$LANE" setup
  [ "$status" -eq 0 ]
  [ -f "$LANE_ROOT/demo/x/.setup-ran" ]
  run "$LANE" teardown
  [ "$status" -eq 0 ]
  [ -f "$BATS_TEST_TMPDIR/teardown-ran" ]
}

@test "setup refuses a Main checkout and a worktree outside the Lane root" {
  fixture demo
  run "$LANE" setup "$LANE_PROJECTS/demo"
  [ "$status" -ne 0 ]
  [[ $output == *"Main checkout, not a Lane"* ]]
  git -C "$LANE_PROJECTS/demo" worktree add --quiet -b elsewhere "$BATS_TEST_TMPDIR/elsewhere"
  run "$LANE" setup "$BATS_TEST_TMPDIR/elsewhere"
  [ "$status" -ne 0 ]
  [[ $output == *"is not a Lane"* ]]
}

@test "teardown runs lane-teardown and leaves the worktree and branch" {
  fixture demo
  git_lane demo x
  run "$LANE" teardown "$LANE_ROOT/demo/x"
  [ "$status" -eq 0 ]
  [ -f "$BATS_TEST_TMPDIR/teardown-ran" ]
  [ -d "$LANE_ROOT/demo/x" ]
  git -C "$LANE_PROJECTS/demo" show-ref --verify --quiet refs/heads/feature-x
}

@test "teardown fails when lane-teardown refuses" {
  fixture demo
  git_lane demo x
  touch "$LANE_ROOT/demo/x/BLOCK"
  run "$LANE" teardown "$LANE_ROOT/demo/x"
  [ "$status" -ne 0 ]
  [[ $output == *"lane-teardown failed"* ]]
}

# --- keeping wt's default branch at the .lane base -------------------------

@test "with wt installed, new points worktrunk.default-branch at the .lane base" {
  fake_wt
  fixture demo
  dev_base demo
  "$LANE" new demo x >/dev/null 2>&1
  [ "$(git -C "$LANE_PROJECTS/demo" config worktrunk.default-branch)" = dev ]
}

@test "without a .lane, lane leaves worktrunk.default-branch alone" {
  fake_wt
  fixture plain
  "$LANE" new plain x >/dev/null 2>&1
  run git -C "$LANE_PROJECTS/plain" config worktrunk.default-branch
  [ "$status" -ne 0 ]
}

@test "setup --base refuses a Lane wt cut from the wrong branch before the setting was right" {
  fake_wt
  fixture demo
  dev_base demo
  git_lane demo x main
  run "$LANE" setup --base main "$LANE_ROOT/demo/x"
  [ "$status" -ne 0 ]
  [[ $output == *"cut from main, but .lane names dev"* ]]
  [ ! -f "$LANE_ROOT/demo/x/.setup-ran" ]
  [ "$(git -C "$LANE_PROJECTS/demo" config worktrunk.default-branch)" = dev ]
}

@test "setup --base accepts a base chosen on purpose once the setting is right" {
  fake_wt
  fixture demo
  dev_base demo
  git -C "$LANE_PROJECTS/demo" config worktrunk.default-branch dev
  git_lane demo x main
  run "$LANE" setup --base main "$LANE_ROOT/demo/x"
  [ "$status" -eq 0 ]
}

# --- wt with the dotfiles config ---------------------------------------------

@test "wt switch --create makes the Lane lane would make, set up, without approval" {
  need_wt
  fixture demo
  cd "$LANE_PROJECTS/demo"
  run wt switch --create feature-x --no-cd </dev/null
  [ "$status" -eq 0 ]
  [ "$(git -C "$LANE_ROOT/demo/x" branch --show-current)" = feature-x ]
  [ "$(cat "$LANE_ROOT/demo/x/.setup-ran")" = main-env ]
  [ "$("$LANE" project "$LANE_ROOT/demo/x")" = demo-x ]
}

@test "setup refuses a Lane whose name or branch breaks the name rule, before lane-setup" {
  fixture demo
  mkdir -p "$LANE_ROOT/demo"
  git -C "$LANE_PROJECTS/demo" worktree add --quiet -b feature-Foo_bar "$LANE_ROOT/demo/Foo_bar"
  run "$LANE" setup "$LANE_ROOT/demo/Foo_bar"
  [ "$status" -ne 0 ]
  [[ $output == *"lower-case letters, digits and dashes"* ]]
  [[ $output == *"wt remove -D feature-Foo_bar"* ]]
  [ ! -e "$LANE_ROOT/demo/Foo_bar/.setup-ran" ]
  # A valid directory does not save a branch the repo would derive a name from.
  git -C "$LANE_PROJECTS/demo" worktree add --quiet -b feature-x_y "$LANE_ROOT/demo/xy"
  run "$LANE" setup "$LANE_ROOT/demo/xy"
  [ "$status" -ne 0 ]
  [ ! -e "$LANE_ROOT/demo/xy/.setup-ran" ]
}

@test "setup accepts a slash branch, which repos turn into dashes" {
  fixture demo
  mkdir -p "$LANE_ROOT/demo"
  git -C "$LANE_PROJECTS/demo" worktree add --quiet -b fix/a-b "$LANE_ROOT/demo/fix-a-b"
  run "$LANE" setup "$LANE_ROOT/demo/fix-a-b"
  [ "$status" -eq 0 ]
  [ "$(cat "$LANE_ROOT/demo/fix-a-b/.setup-ran")" = main-env ]
}

@test "wt switch --create refuses a branch that breaks the name rule" {
  need_wt
  fixture demo
  cd "$LANE_PROJECTS/demo"
  run wt switch --create feature-Foo_bar --no-cd </dev/null
  [ "$status" -ne 0 ]
  [[ $output == *"lower-case letters, digits and dashes"* ]]
}

@test "wt cuts from the .lane base once lane has run, and refuses the first Lane it cut wrong" {
  need_wt
  fixture demo
  dev_base demo
  cd "$LANE_PROJECTS/demo"
  run wt switch --create feature-x --no-cd </dev/null
  [ "$status" -ne 0 ]
  [[ $output == *".lane names dev"* ]]
  wt remove -D feature-x --foreground --no-hooks </dev/null
  run wt switch --create feature-y --no-cd </dev/null
  [ "$status" -eq 0 ]
  [ "$(git -C "$LANE_ROOT/demo/y" rev-parse HEAD)" = "$(git -C "$LANE_PROJECTS/demo" rev-parse dev)" ]
}

@test "wt remove runs lane teardown, and a refusing lane-teardown keeps the Lane" {
  need_wt
  fixture demo
  cd "$LANE_PROJECTS/demo"
  wt switch --create feature-x --no-cd </dev/null
  touch "$LANE_ROOT/demo/x/BLOCK"
  run wt remove feature-x --foreground </dev/null
  [ "$status" -ne 0 ]
  [ -d "$LANE_ROOT/demo/x" ]
  rm "$LANE_ROOT/demo/x/BLOCK"
  run wt remove feature-x --foreground </dev/null
  [ "$status" -eq 0 ]
  [ -f "$BATS_TEST_TMPDIR/teardown-ran" ]
  [ ! -e "$LANE_ROOT/demo/x" ]
}

@test "lane rm removes a Lane wt made" {
  need_wt
  fixture demo
  cd "$LANE_PROJECTS/demo"
  wt switch --create feature-x --no-cd </dev/null
  run "$LANE" rm demo x
  [ "$status" -eq 0 ]
  [ ! -e "$LANE_ROOT/demo/x" ]
}
