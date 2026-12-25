#!/usr/bin/env bats
# foreign-pushes against a fake `gh` that answers from files. Run with
# `just test`. Nothing here talks to GitHub.

bats_require_minimum_version 1.5.0

TOOL=$BATS_TEST_DIRNAME/../local/bin/foreign-pushes

setup() {
  export FAKE=$BATS_TEST_TMPDIR/gh-data
  mkdir -p "$FAKE" "$BATS_TEST_TMPDIR/bin"
  export PATH=$BATS_TEST_TMPDIR/bin:$PATH
  # Answers `gh api [flags] <path> [flags]` with $FAKE/<path, / and ? as _>.
  # A missing file is an API error, as is a path the tool should not ask for.
  cat >"$BATS_TEST_TMPDIR/bin/gh" <<'GH'
#!/usr/bin/env bash
for a in "$@"; do case $a in user | orgs/* | repos/*) path=$a ;; esac; done
echo "$path" >>"$FAKE/calls"
file=$FAKE/${path//[\/?]/_}
[ -r "$file" ] || { echo "gh: Not Found (HTTP 404): $path" >&2; exit 1; }
cat "$file"
GH
  chmod +x "$BATS_TEST_TMPDIR/bin/gh"
  echo '{"login":"owner"}' >"$FAKE/user"
  repos '[{"name":"one","default_branch":"main"}]'
}

repos() { echo "$1" >"$FAKE/orgs_acme_repos_per_page=100"; }
activity() { cat >"$FAKE/repos_acme_$1_activity_per_page=100&time_period=${2:-week}"; }
event() { # type ref actor
  printf '{"timestamp":"2026-01-02T03:04:05Z","activity_type":"%s","ref":"refs/heads/%s","actor":%s,"before":"aaaaaaaaaa","after":"bbbbbbbbbb"}' \
    "$1" "$2" "$([ "$3" = null ] && echo null || echo "{\"login\":\"$3\"}")"
}

@test "a push to main by someone else is listed with repo, branch, type, actor and time" {
  activity one <<<"[$(event push main bot)]"
  run --separate-stderr "$TOOL" acme
  [ "$status" -eq 1 ]
  [ "${#lines[@]}" -eq 1 ]
  [[ $output == *2026-01-02T03:04:05Z* && $output == *one* && $output == *main* && $output == *push* && $output == *bot* ]]
}

@test "force-pushes and merges by someone else are listed too" {
  activity one <<<"[$(event force_push main bot),$(event pr_merge dev bot)]"
  run --separate-stderr "$TOOL" acme
  [ "$status" -eq 1 ]
  [ "${#lines[@]}" -eq 2 ]
  [[ $output == *force_push* && $output == *pr_merge* ]]
}

@test "the caller's own activity and other branches are left out, in one line" {
  activity one <<<"[$(event push main owner),$(event pr_merge dev Owner),$(event push feature-x bot)]"
  run --separate-stderr "$TOOL" acme
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 1 ]
  [[ $output == *"1 repo"* && $output == *owner* ]]
}

@test "a repo's default branch is watched whatever its name" {
  repos '[{"name":"one","default_branch":"trunk"}]'
  activity one <<<"[$(event push trunk bot)]"
  run --separate-stderr "$TOOL" acme
  [ "$status" -eq 1 ]
  [[ $output == *trunk* ]]
}

@test "--branch adds a branch to watch" {
  activity one <<<"[$(event push wip bot)]"
  run --separate-stderr "$TOOL" acme
  [ "$status" -eq 0 ]
  run --separate-stderr "$TOOL" acme --branch wip
  [ "$status" -eq 1 ]
  [[ $output == *wip* ]]
}

@test "--since sets the period" {
  activity one month <<<"[$(event push main bot)]"
  run --separate-stderr "$TOOL" --since month acme
  [ "$status" -eq 1 ]
}

@test "activity with no actor counts as someone else's" {
  activity one <<<"[$(event push main null)]"
  run --separate-stderr "$TOOL" acme
  [ "$status" -eq 1 ]
  [[ $output == *unknown* ]]
}

@test "every page and every repo is read" {
  repos '[{"name":"one","default_branch":"main"}][{"name":"two","default_branch":"main"}]'
  activity one <<<"[$(event push main owner)][$(event push main bot)]"
  activity two <<<"[$(event push main bot)]"
  run --separate-stderr "$TOOL" acme
  [ "$status" -eq 1 ]
  [ "${#lines[@]}" -eq 2 ]
}

@test "a repo that cannot be read is an error, never an all-clear" {
  repos '[{"name":"one","default_branch":"main"},{"name":"two","default_branch":"main"}]'
  activity one <<<"[]"
  run --separate-stderr "$TOOL" acme
  [ "$status" -eq 2 ]
  [ -z "$output" ]
  [[ $stderr == *two* ]]
}

@test "what was found is still shown when another repo cannot be read" {
  repos '[{"name":"one","default_branch":"main"},{"name":"two","default_branch":"main"}]'
  activity one <<<"[$(event push main bot)]"
  run --separate-stderr "$TOOL" acme
  [ "$status" -eq 2 ]
  [[ $output == *bot* ]]
}

@test "an organisation with no visible repos is an error" {
  repos '[]'
  run --separate-stderr "$TOOL" acme
  [ "$status" -eq 2 ]
  [ -z "$output" ]
}

@test "wrong usage exits 2 and asks GitHub nothing" {
  run "$TOOL"
  [ "$status" -eq 2 ]
  run "$TOOL" acme --since fortnight
  [ "$status" -eq 2 ]
  run "$TOOL" acme other
  [ "$status" -eq 2 ]
  [ ! -e "$FAKE/calls" ]
}
