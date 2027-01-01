#!/usr/bin/env bats
# local/bin/gh: which gh the wrapper runs. Run with `just test`. Every gh and
# mise here is a stub; nothing reaches GitHub.

WRAPPER=$BATS_TEST_DIRNAME/../local/bin/gh

stub() { # <path> <body>
  mkdir -p "$(dirname "$1")"
  printf '#!/bin/sh\n%s\n' "$2" >"$1"
  chmod +x "$1"
}

setup() {
  T=$BATS_TEST_TMPDIR
  export HOME=$T/home
  unset GH_TOKEN
  mkdir -p "$T/wrapper"
  ln -s "$WRAPPER" "$T/wrapper/gh"
  stub "$T/system/gh" 'echo "system $*"'
  stub "$T/mise/shims/gh" 'echo "shim was run"; exit 99'
  PATH=$T/mise/shims:$T/wrapper:$T/system:$PATH
}

@test "mise has no gh for this directory: its shim is skipped" {
  stub "$T/system/mise" 'exit 1'
  run "$T/wrapper/gh" pr list
  [ "$status" -eq 0 ]
  [ "$output" = "system pr list" ]
}

@test "mise has a gh for this directory: that one is run" {
  stub "$T/pinned/gh" 'echo "pinned $*"'
  stub "$T/system/mise" "echo $T/pinned/gh"
  run "$T/wrapper/gh" pr list
  [ "$status" -eq 0 ]
  [ "$output" = "pinned pr list" ]
}

@test "no mise: the next gh is run" {
  rm "$T/mise/shims/gh"
  run "$T/wrapper/gh" --version
  [ "$output" = "system --version" ]
}

@test "the seat's token is passed on, and an explicit one wins" {
  mkdir -p "$HOME/.config/s0n/secrets"
  echo from-file >"$HOME/.config/s0n/secrets/github.token"
  rm "$T/mise/shims/gh"
  stub "$T/system/gh" 'echo "$GH_TOKEN"'
  run "$T/wrapper/gh"
  [ "$output" = from-file ]
  GH_TOKEN=mine run "$T/wrapper/gh"
  [ "$output" = mine ]
}
