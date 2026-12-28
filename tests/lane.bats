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

@test "new finds a make lane-setup that recurses into a dir it creates" {
  fixture demo none
  local dir=$LANE_PROJECTS/demo
  printf 'lane-setup:\n\tmkdir -p sub && printf "inner:\\n\\ttouch ../.setup-ran\\n" >sub/Makefile\n\t$(MAKE) -C sub inner\n' >"$dir/Makefile"
  printf '/sub/\n' >>"$dir/.gitignore"
  git -C "$dir" add -A
  git -C "$dir" commit --quiet -m make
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

@test "a listed symlink that does not resolve here is copied as the link" {
  include_fixture
  ln -s /usr/share/nowhere/db.php "$LANE_PROJECTS/demo/.env.link"
  printf '.env.link\n' >>"$LANE_PROJECTS/demo/.gitignore"
  printf '.env.link\n' >>"$LANE_PROJECTS/demo/.worktreeinclude"
  git -C "$LANE_PROJECTS/demo" commit --quiet -am "dangling link"
  run "$LANE" new demo x
  [ "$status" -eq 0 ]
  [ "$(readlink "$LANE_ROOT/demo/x/.env.link")" = /usr/share/nowhere/db.php ]
  [ "$(cat "$LANE_ROOT/demo/x/.env")" = main-env ]
}

@test "a listed directory that is a git repo of its own is copied whole" {
  include_fixture
  git init --quiet "$LANE_PROJECTS/demo/secrets/nested"
  echo inner >"$LANE_PROJECTS/demo/secrets/nested/file"
  run "$LANE" new demo x
  [ "$status" -eq 0 ]
  [ "$(cat "$LANE_ROOT/demo/x/secrets/nested/file")" = inner ]
  [ "$(cat "$LANE_ROOT/demo/x/secrets/deep/key")" = key ]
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

# --- lane ls and safe removal -----------------------------------------------

# Give the fixture repo <name> a dev branch one commit ahead of main, named
# as its Lane base in a committed .lane file.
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

@test "new cuts the Lane from the base branch .lane names" {
  fixture demo none
  dev_base demo
  run "$LANE" new demo x
  [ "$status" -eq 0 ]
  [ "$(git -C "$LANE_ROOT/demo/x" rev-parse HEAD)" = "$(git -C "$LANE_PROJECTS/demo" rev-parse dev)" ]
}

@test "rm counts a Lane merged into the .lane base as merged, and one merged only into main as not" {
  fixture demo none
  dev_base demo
  "$LANE" new demo x >/dev/null 2>&1
  "$LANE" new demo y >/dev/null 2>&1
  git -C "$LANE_ROOT/demo/x" commit --quiet --allow-empty -m "work x"
  git -C "$LANE_ROOT/demo/y" commit --quiet --allow-empty -m "work y"
  git -C "$LANE_PROJECTS/demo" switch --quiet dev
  git -C "$LANE_PROJECTS/demo" merge --quiet --no-ff -m "Merge x" feature-x
  git -C "$LANE_PROJECTS/demo" switch --quiet main
  git -C "$LANE_PROJECTS/demo" merge --quiet --no-ff -m "Merge y" feature-y
  run "$LANE" rm demo x
  [ "$status" -eq 0 ]
  run "$LANE" rm demo y
  [ "$status" -ne 0 ]
  [[ $output == *"not merged into dev"* ]]
}

@test "new refuses a .lane base branch that does not exist" {
  fixture demo none
  printf '[lane]\n\tbase = nope\n' >"$LANE_PROJECTS/demo/.lane"
  run "$LANE" new demo x
  [ "$status" -ne 0 ]
  [[ $output == *"base branch nope"* ]]
  [ ! -e "$LANE_ROOT/demo/x" ]
}

# Give the fixture repo <name> a bare origin with main pushed and origin/HEAD set.
with_origin() {
  local dir=$LANE_PROJECTS/$1
  git init --quiet --bare "$BATS_TEST_TMPDIR/$1.git"
  git -C "$dir" remote add origin "$BATS_TEST_TMPDIR/$1.git"
  git -C "$dir" push --quiet -u origin main
  git -C "$dir" remote set-head origin main
}

# The `lane ls` row for <repo> <lane>, columns squeezed to single spaces.
ls_row() {
  "$LANE" ls 2>/dev/null | tr -s ' ' | grep "^$1 $2 "
}

@test "ls shows each Lane's repo, branch and whether it is clean, merged and pushed" {
  fixture demo none
  fixture other none
  with_origin demo
  for l in fresh dirty ahead pushed; do "$LANE" new demo $l >/dev/null 2>&1; done
  "$LANE" new other one >/dev/null 2>&1
  echo x >"$LANE_ROOT/demo/dirty/file"
  git -C "$LANE_ROOT/demo/ahead" commit --quiet --allow-empty -m "ahead work"
  git -C "$LANE_ROOT/demo/pushed" commit --quiet --allow-empty -m "pushed work"
  git -C "$LANE_ROOT/demo/pushed" push --quiet -u origin feature-pushed
  run "$LANE" ls
  [ "$status" -eq 0 ]
  [[ ${lines[0]} == REPO* ]]
  [ "$(ls_row demo fresh)" = "demo fresh feature-fresh yes yes yes" ]
  [ "$(ls_row demo dirty)" = "demo dirty feature-dirty no yes yes" ]
  [ "$(ls_row demo ahead)" = "demo ahead feature-ahead yes no no(1)" ]
  [ "$(ls_row demo pushed)" = "demo pushed feature-pushed yes no yes" ]
  [ "$(ls_row other one)" = "other one feature-one yes yes yes" ]
}

@test "ls works when a folder in the repo has the base branch's name" {
  fixture demo none
  mkdir "$LANE_PROJECTS/demo/dev"
  touch "$LANE_PROJECTS/demo/dev/file"
  git -C "$LANE_PROJECTS/demo" add dev
  dev_base demo
  "$LANE" new demo x >/dev/null 2>&1
  git -C "$LANE_ROOT/demo/x" commit --quiet --allow-empty -m work
  run "$LANE" ls
  [ "$status" -eq 0 ]
  [ "$(ls_row demo x)" = "demo x feature-x yes no no(1)" ]
}

@test "ls <repo> lists only that repo's Lanes, and ls with none says so" {
  fixture demo none
  fixture other none
  run --separate-stderr "$LANE" ls
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  [[ $stderr == *"no Lanes"* ]]
  "$LANE" new demo a >/dev/null 2>&1
  "$LANE" new other b >/dev/null 2>&1
  run "$LANE" ls other
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 2 ]
  [[ ${lines[1]} == other* ]]
}

@test "rm keeps an unmerged Lane whose commits are pushed nowhere, and says so" {
  fixture demo
  with_origin demo
  "$LANE" new demo x >/dev/null 2>&1
  git -C "$LANE_ROOT/demo/x" commit --quiet --allow-empty -m work
  run "$LANE" rm demo x
  [ "$status" -ne 0 ]
  [[ $output == *"not merged"* ]]
  [[ $output == *"1 commit(s) not pushed"* ]]
  [ -d "$LANE_ROOT/demo/x" ]
  [ ! -e "$BATS_TEST_TMPDIR/teardown-ran" ]
}

@test "rm keeps a pushed but unmerged Lane, and says it is pushed" {
  fixture demo
  with_origin demo
  "$LANE" new demo x >/dev/null 2>&1
  git -C "$LANE_ROOT/demo/x" commit --quiet --allow-empty -m work
  git -C "$LANE_ROOT/demo/x" push --quiet -u origin feature-x
  run "$LANE" rm demo x
  [ "$status" -ne 0 ]
  [[ $output == *"not merged"* ]]
  [[ $output == *"pushed"* ]]
  [[ $output != *"not pushed"* ]]
  [ -d "$LANE_ROOT/demo/x" ]
}

@test "rm removes a Lane merged on the remote before the Main checkout pulled" {
  fixture demo none
  with_origin demo
  "$LANE" new demo x >/dev/null 2>&1
  git -C "$LANE_ROOT/demo/x" commit --quiet --allow-empty -m work
  git -C "$LANE_ROOT/demo/x" push --quiet origin feature-x:main
  git -C "$LANE_PROJECTS/demo" fetch --quiet
  run "$LANE" rm demo x
  [ "$status" -eq 0 ]
  [ ! -e "$LANE_ROOT/demo/x" ]
}

# --- Runtime isolation -------------------------------------------------------
# These run real containers on the local docker daemon, so the fixture repo
# gets a name no real project uses, and every test removes what it started.

RT_REPO=lanebats

has_docker() {
  command -v docker >/dev/null && docker info >/dev/null 2>&1 &&
    docker image inspect busybox:1.36.1 >/dev/null 2>&1
}

# A repo whose compose file publishes one daemon-chosen port and keeps a
# named volume, without hard-coding a project, container name or host port.
compose_fixture() {
  has_docker || skip "needs docker and the busybox:1.36.1 image"
  USES_DOCKER=1
  local dir=$LANE_PROJECTS/$RT_REPO
  git init --quiet "$dir"
  cat >"$dir/compose.yaml" <<'YAML'
services:
  web:
    image: busybox:1.36.1
    command: ["httpd", "-f", "-p", "80", "-h", "/data"]
    ports: ["127.0.0.1::80"]
    volumes: ["data:/data"]
volumes:
  data:
YAML
  git -C "$dir" add -A
  git -C "$dir" commit --quiet -m init
}

compose_leftovers() {
  local p=$1
  docker ps -aq --filter "label=com.docker.compose.project=$p"
  docker volume ls -q --filter "label=com.docker.compose.project=$p"
  docker network ls -q --filter "label=com.docker.compose.project=$p"
}

teardown() {
  [ -n "${USES_DOCKER:-}" ] || return 0
  local p
  for p in "$RT_REPO" "$RT_REPO-a" "$RT_REPO-b"; do
    docker compose -p "$p" down -v --remove-orphans >/dev/null 2>&1 || true
  done
}

@test "project names the Lane <repo>-<lane> and the Main checkout <repo>, from any subdirectory" {
  fixture demo none
  "$LANE" new demo x >/dev/null 2>&1
  mkdir -p "$LANE_ROOT/demo/x/sub"
  [ "$(cd "$LANE_ROOT/demo/x/sub" && "$LANE" project)" = demo-x ]
  [ "$("$LANE" project "$LANE_ROOT/demo/x")" = demo-x ]
  [ "$("$LANE" project "$LANE_PROJECTS/demo")" = demo ]
  run "$LANE" project "$BATS_TEST_TMPDIR"
  [ "$status" -ne 0 ]
}

@test "project is derived from the path at use, whatever the shell has exported" {
  fixture demo none
  "$LANE" new demo a >/dev/null 2>&1
  "$LANE" new demo b >/dev/null 2>&1
  export COMPOSE_PROJECT_NAME=demo-a
  [ "$(cd "$LANE_ROOT/demo/a" && "$LANE" project "$LANE_ROOT/demo/b")" = demo-b ]
}

@test "two Lanes run side by side on their own ports, and each is looked up from its own directory" {
  compose_fixture
  "$LANE" new "$RT_REPO" a >/dev/null 2>&1
  "$LANE" new "$RT_REPO" b >/dev/null 2>&1
  (cd "$LANE_ROOT/$RT_REPO/a" && "$LANE" compose up -d --quiet-pull) 2>/dev/null
  (cd "$LANE_ROOT/$RT_REPO/b" && COMPOSE_PROJECT_NAME=$RT_REPO-a "$LANE" compose up -d) 2>/dev/null
  [ -n "$(docker ps -q --filter "label=com.docker.compose.project=$RT_REPO-a")" ]
  [ -n "$(docker ps -q --filter "label=com.docker.compose.project=$RT_REPO-b")" ]
  pa=$(cd "$LANE_ROOT/$RT_REPO/a" && "$LANE" compose port web 80)
  pb=$(cd "$LANE_ROOT/$RT_REPO/b" && "$LANE" compose port web 80)
  [[ $pa == 127.0.0.1:* ]]
  [[ $pb == 127.0.0.1:* ]]
  [ "$pa" != "$pb" ]
}

@test "rm removes the Lane's containers, volumes and network, and leaves the other Lane's" {
  compose_fixture
  "$LANE" new "$RT_REPO" a >/dev/null 2>&1
  "$LANE" new "$RT_REPO" b >/dev/null 2>&1
  (cd "$LANE_ROOT/$RT_REPO/a" && "$LANE" compose up -d) 2>/dev/null
  (cd "$LANE_ROOT/$RT_REPO/b" && "$LANE" compose up -d) 2>/dev/null
  run "$LANE" rm "$RT_REPO" a
  [ "$status" -eq 0 ]
  [ -z "$(compose_leftovers "$RT_REPO-a")" ]
  [ -n "$(docker ps -q --filter "label=com.docker.compose.project=$RT_REPO-b")" ]
  run "$LANE" rm "$RT_REPO" b
  [ "$status" -eq 0 ]
  [ -z "$(compose_leftovers "$RT_REPO-b")" ]
}

# --- One running Lane on a fixed-port repo ----------------------------------

# A repo whose compose file fixes a host port, or with $1 = name, a
# container name. The port is picked per test so a busy one doesn't matter.
fixed_fixture() {
  has_docker || skip "needs docker and the busybox:1.36.1 image"
  USES_DOCKER=1
  command -v jq >/dev/null || skip "needs jq"
  local dir=$LANE_PROJECTS/$RT_REPO extra
  FIXED_PORT=$(shuf -i 20000-39999 -n 1)
  if [ "${1:-port}" = name ]; then
    extra="    container_name: $RT_REPO-fixed"
  else
    extra="    ports: [\"127.0.0.1:$FIXED_PORT:80\"]"
  fi
  git init --quiet "$dir"
  cat >"$dir/compose.yaml" <<YAML
services:
  web:
    image: busybox:1.36.1
    command: ["httpd", "-f", "-p", "80"]
$extra
YAML
  git -C "$dir" add -A
  git -C "$dir" commit --quiet -m init
  "$LANE" new "$RT_REPO" a >/dev/null 2>&1
  "$LANE" new "$RT_REPO" b >/dev/null 2>&1
}

running() {
  docker ps -q --filter "label=com.docker.compose.project=$1"
}

@test "a second Lane may not start while the first holds the fixed port, and is told which Lane holds it" {
  fixed_fixture port
  (cd "$LANE_ROOT/$RT_REPO/a" && "$LANE" compose up -d) 2>/dev/null
  [ -n "$(running "$RT_REPO-a")" ]
  cd "$LANE_ROOT/$RT_REPO/b"
  run "$LANE" compose up -d
  [ "$status" -ne 0 ]
  [[ $output == *"port $FIXED_PORT"* ]]
  [[ $output == *"Lane $RT_REPO/a"* ]]
  [ -z "$(running "$RT_REPO-b")" ]
  [ -z "$(docker ps -aq --filter "label=com.docker.compose.project=$RT_REPO-b")" ]
}

@test "the refusal clears as soon as the holding Lane's runtime stops, and leaves no lock behind" {
  fixed_fixture port
  (cd "$LANE_ROOT/$RT_REPO/a" && "$LANE" compose up -d) 2>/dev/null
  (cd "$LANE_ROOT/$RT_REPO/a" && "$LANE" compose stop) 2>/dev/null
  cd "$LANE_ROOT/$RT_REPO/b"
  run "$LANE" compose up -d
  [ "$status" -eq 0 ]
  [ -n "$(running "$RT_REPO-b")" ]
  [ -z "$(git -C "$LANE_ROOT/$RT_REPO/a" status --porcelain --ignored)" ]
  [ -z "$(git -C "$LANE_ROOT/$RT_REPO/b" status --porcelain --ignored)" ]
}

@test "a fixed container name is held the same way" {
  fixed_fixture name
  (cd "$LANE_ROOT/$RT_REPO/a" && "$LANE" compose up -d) 2>/dev/null
  cd "$LANE_ROOT/$RT_REPO/b"
  run "$LANE" compose up -d
  [ "$status" -ne 0 ]
  [[ $output == *"container name $RT_REPO-fixed"* ]]
  [[ $output == *"Lane $RT_REPO/a"* ]]
}

@test "a Lane may restart its own fixed-port runtime, and the Main checkout counts as a holder" {
  fixed_fixture port
  cd "$LANE_ROOT/$RT_REPO/a"
  run "$LANE" compose up -d
  [ "$status" -eq 0 ]
  run "$LANE" compose up -d --force-recreate
  [ "$status" -eq 0 ]
  run "$LANE" compose down
  cd "$LANE_PROJECTS/$RT_REPO"
  "$LANE" compose up -d 2>/dev/null
  cd "$LANE_ROOT/$RT_REPO/b"
  run "$LANE" compose up -d
  [ "$status" -ne 0 ]
  [[ $output == *"Main checkout"* ]]
}

# --- lane prune ---------------------------------------------------------------

@test "prune removes a clean, merged Lane and keeps dirty and unmerged ones, saying why" {
  fixture demo none
  "$LANE" new demo done >/dev/null 2>&1
  "$LANE" new demo dirty >/dev/null 2>&1
  "$LANE" new demo open >/dev/null 2>&1
  touch "$LANE_ROOT/demo/dirty/new-file"
  git -C "$LANE_ROOT/demo/open" commit --quiet --allow-empty -m "work"
  run "$LANE" prune --min-age 0
  [ "$status" -eq 0 ]
  [ ! -e "$LANE_ROOT/demo/done" ]
  ! git -C "$LANE_PROJECTS/demo" show-ref --verify --quiet refs/heads/feature-done
  [ -d "$LANE_ROOT/demo/dirty" ]
  [ -d "$LANE_ROOT/demo/open" ]
  [[ $output == *"kept demo/dirty: uncommitted changes"* ]]
  [[ $output == *"kept demo/open: not merged into main"* ]]
  [[ $output == *"removed 1 Lane(s), kept 2"* ]]
}

@test "prune runs lane-teardown through lane rm" {
  fixture demo
  "$LANE" new demo x >/dev/null 2>&1
  run "$LANE" prune --min-age 0
  [ "$status" -eq 0 ]
  [ -f "$BATS_TEST_TMPDIR/teardown-ran" ]
  [ ! -e "$LANE_ROOT/demo/x" ]
}

@test "prune -n lists what it would remove and removes nothing" {
  fixture demo none
  "$LANE" new demo x >/dev/null 2>&1
  run "$LANE" prune -n --min-age 0
  [ "$status" -eq 0 ]
  [[ $output == *"would remove demo/x"* ]]
  [ -d "$LANE_ROOT/demo/x" ]
}

@test "prune keeps a Lane changed within --min-age, which defaults to an hour" {
  fixture demo none
  "$LANE" new demo x >/dev/null 2>&1
  run "$LANE" prune
  [ "$status" -eq 0 ]
  [[ $output == *"kept demo/x: a file changed in the last 60 minutes"* ]]
  [ -d "$LANE_ROOT/demo/x" ]
  find "$LANE_ROOT/demo/x" -path "$LANE_ROOT/demo/x/.git" -prune -o -exec touch -d '2 hours ago' {} +
  run "$LANE" prune
  [ "$status" -eq 0 ]
  [ ! -e "$LANE_ROOT/demo/x" ]
}

@test "prune keeps a Lane some process has as its working directory" {
  [ -d /proc/self ] || skip "no /proc"
  fixture demo none
  "$LANE" new demo x >/dev/null 2>&1
  mkdir "$LANE_ROOT/demo/x/sub"
  (cd "$LANE_ROOT/demo/x/sub" && exec sleep 30) 3>&- &
  local pid=$!
  run "$LANE" prune --min-age 0
  kill "$pid"
  [ "$status" -eq 0 ]
  [[ $output == *"kept demo/x: a process is working in it"* ]]
  [ -d "$LANE_ROOT/demo/x" ]
}

@test "prune keeps a Lane not on feature-<lane>, and limits itself to one repo when named" {
  fixture demo none
  fixture other none
  "$LANE" new demo x >/dev/null 2>&1
  git -C "$LANE_ROOT/demo/x" switch --quiet -c something-else
  "$LANE" new other y >/dev/null 2>&1
  run "$LANE" prune --min-age 0 demo
  [ "$status" -eq 0 ]
  [[ $output == *"kept demo/x: on something-else, not feature-x"* ]]
  [ -d "$LANE_ROOT/other/y" ]
}

@test "prune refuses a bad --min-age" {
  run "$LANE" prune --min-age soon
  [ "$status" -ne 0 ]
  [[ $output == *"--min-age needs a number"* ]]
}
