# Beware of current working directory! Defaults to directory of justfile.
# e.g. : just -d . -f ~/.justfile repomix
# TODO: We likely want to introduce home dir setup via just. We may want to introduce a dedicated justfile for that

# The repo's own directory, through the ~/.justfile symlink: justfile_directory()
# is where just FOUND the file, which from $HOME is $HOME, not this repo.
repo := parent_directory(canonicalize(justfile()))

help:
  @just --list

# Run the bats suites for this repo's own tools (tests/ is rcm-excluded).
test:
  bats {{repo}}/tests

# git sync
git-sync:
  git pull
  git submodule update --init --recursive

# rcm sync — the one entrypoint, on a workstation and on a provisioned node
# alike. The rcrc recognizes which. Keep it non-interactive: provisioning runs
# it with no tty, where a prompt is answered "no".
rcm-sync:
  cd "$HOME" && env RCRC="{{repo}}/rcrc" rcup -v

# Fails on any startup error (failed spec, E-error, ERROR notify, including
# plugins loaded on VeryLazy); :checkhealth ERRORs are listed but only
# inform, as headless has no terminal graphics or UI. Syncs rcm first, so a
# new file under config/nvim is linked before it is checked. Headless
# mason-lspconfig skips ensure_installed: a missing server only shows up
# interactively. The probe is misc/nvim-check.lua.
# Headless start of the linked nvim config; exits non-zero on a startup error
nvim-check: rcm-sync
  #!/usr/bin/env bash
  set -uo pipefail
  err=$(mktemp); trap 'rm -f "$err"' EXIT
  cd "$HOME" && timeout 300 nvim --headless --cmd "luafile {{repo}}/misc/nvim-check.lua" 2>"$err"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    echo "== nvim stderr"; tr '\r' '\n' <"$err" | grep -v '^checkhealth:' | tail -n 40
    [ "$rc" -eq 124 ] && echo "nvim-check: FAIL (timed out after 300s)"
  fi
  exit "$rc"

# Only links into the dotfiles dirs: 3 levels below $HOME (as before), and at
# any depth where a file git has seen deleted (in history or the working tree)
# was linked. No unbounded walk of $HOME, which takes very long on a desktop.
# Split out of rcm-sync because it prompts, once per link.
# Remove dotfile symlinks left dangling by a source that moved or went away
rcm-clean:
  #!/usr/bin/env bash
  set -uo pipefail
  roots=()
  for d in "$HOME/dotfiles-local" "$HOME/dotfiles-user" "$HOME/dotfiles" "{{repo}}"; do
    roots+=("$(realpath -m -- "$d")")
  done
  into_dotfiles() {
    local t
    t=$(readlink -- "$1")
    [[ $t == /* ]] || t="$(dirname -- "$1")/$t"
    t=$(realpath -m -- "$t")
    for r in "${roots[@]}"; do [[ $t == "$r"/* ]] && return 0; done
    return 1
  }
  declare -A seen=()
  dangling=()
  add() {
    [ -L "$1" ] && [ ! -e "$1" ] && [ -z "${seen[$1]:-}" ] && into_dotfiles "$1" || return 0
    seen[$1]=1
    dangling+=("$1")
  }
  while IFS= read -r -d '' l; do add "$l"; done < <(find "$HOME" -maxdepth 3 -type l -print0 2>/dev/null)
  # rcm links repo path P (minus a tag-*/ or host-*/ prefix) as $HOME/.P
  while IFS= read -r p; do
    p=${p#tag-*/}
    p=${p#host-*/}
    add "$HOME/.$p"
  done < <({ git -C "{{repo}}" log --no-renames --diff-filter=D --name-only --format=; git -C "{{repo}}" diff --no-renames --name-only --diff-filter=D HEAD; } | sort -u)
  if [ ${#dangling[@]} -eq 0 ]; then
    echo "rcm-clean: no dangling dotfiles links"
    exit 0
  fi
  rm -i -- "${dangling[@]}"

# Give Claude Code worktree sessions and subagents real Lanes: register the
# lane-claude-hook WorktreeCreate and WorktreeRemove hooks in
# ~/.claude/settings.json, which is not tracked here. Safe to re-run.
claude-lane-hooks:
  "$HOME/.local/bin/lane-claude-hook" install

# Record the shell commands coding agents run in atuin, tagged by agent
# (`atuin search --author '$all-agent'`). atuin writes the hooks into each
# agent's own config, none of it tracked here; safe to re-run (also after an
# atuin or agent upgrade). Only agents installed here are passed. Deliberately
# `--only`: a bare `atuin setup` also rewrites the tracked atuin config.
atuin-agents:
  #!/usr/bin/env bash
  set -euo pipefail
  agents=()
  for pair in claude:claude-code hermes:hermes omp:omp opencode:opencode; do
    command -v "${pair%%:*}" >/dev/null && agents+=("${pair#*:}")
  done
  [ ${#agents[@]} -gt 0 ] || { echo "no supported agent installed"; exit 0; }
  atuin setup --only --no-import --agent-history --agents "$(IFS=,; echo "${agents[*]}")"

# Worktrunk's plugin for the agents other than Claude Code (which s0u gets
# from config/s0u/overlay.d/00-base.yml): the 🤖/💬 activity markers in
# `wt list`, plus the /worktrunk skill where the agent takes skills. Only
# agents installed here are touched. `wt` writes its own copy of the plugin,
# and a re-run rewrites a copy that differs, so the files follow the pacman
# `wt`. Antigravity's comes from GitHub instead: added when missing, fetched
# again only with `refresh` (`just upgrade` passes it).

# Install Worktrunk's plugin into the other agents installed here
wt-agents mode="":
  #!/usr/bin/env bash
  set -uo pipefail
  command -v wt >/dev/null || { echo "wt-agents: no wt, skipped"; exit 0; }
  failed=()
  for a in codex opencode pi omp; do
    command -v "$a" >/dev/null || continue
    echo "wt-agents: $a"
    wt -y config plugins "$a" install </dev/null || failed+=("$a")
  done
  if command -v agy >/dev/null; then
    if [ "{{mode}}" = refresh ] || ! agy plugin list 2>/dev/null | grep -q '^- worktrunk '; then
      echo "wt-agents: agy"
      agy plugin install https://github.com/max-sixty/worktrunk </dev/null >/dev/null || failed+=(agy)
    else
      echo "wt-agents: agy already has worktrunk"
    fi
  fi
  [ ${#failed[@]} -eq 0 ] || { echo "wt-agents: failed: ${failed[*]}" >&2; exit 1; }

# Worktrunk's shell integration for nushell: `wt` as a custom command, so
# `wt switch` cds the shell, plus completion. Bash and zsh eval
# `wt config shell init` from their rc files; nu cannot eval, so `wt` writes
# its wrapper to nu's vendor autoload directory (outside this repo), which nu
# loads on its own. The file is generated, and an older one warns "shell
# wrapper is out of date", so provision and upgrade both rewrite it.

# Write Worktrunk's nushell wrapper where both wt and nu are installed
wt-nu:
  #!/usr/bin/env bash
  set -euo pipefail
  if ! command -v wt >/dev/null || ! command -v nu >/dev/null; then
    echo "wt-nu: no wt or no nu, skipped"; exit 0
  fi
  wt -y config shell install nu </dev/null

# Tab completion for `backlog` (config/mise/conf.d/backlog.toml) in bash. The
# tool writes its script to ~/.local/share/bash-completion/completions, where
# bash-completion finds it by command name, so no rc file sources it: ignore
# the `~/.bashrc` advice it prints. The mise shims are put on PATH here because
# a first provision runs in a shell that does not have them yet.

# Write backlog's bash completion where backlog is installed
backlog-completion:
  #!/usr/bin/env bash
  set -euo pipefail
  cd "$HOME"
  PATH="${MISE_DATA_DIR:-$HOME/.local/share/mise}/shims:$PATH"
  command -v backlog >/dev/null || { echo "backlog-completion: no backlog, skipped"; exit 0; }
  backlog completion install --shell bash </dev/null

# Create a repomix output file
[no-cd]
repomix:
  repomix 

# Create automation entry in gnome-keyring
create-ks-secret key:
  secret-tool store --label="auto {{key}}" path "/automation/{{key}}"

# Deep merge all JSON files - make sure to quote the glob "*.json"
json-merge glob:
    jq -s 'reduce .[] as $item ({}; . * $item)' {{glob}}

# --- s0u: the home framework ------------------------------------------------
# What this home does for itself (sovera1gn-n0des ADR-0055): the machinery is
# the collection sovera1gn.us3rs (s0u), this repo holds only the pin below,
# the overlay (config/s0u/overlay.d, plus each seat's own fragment under
# tag-user-<login>/, which s0u reads from ~/.config/s0u/overlay.d) and the
# ansible-core declaration
# (config/mise/conf.d/s0u.toml). The node framework never runs this recipe and
# this recipe never runs the node's: their only seam is the seat manifest
# ~/.config/s0n/seat.yml, absent on a machine no node manages.
#
# s0u comes from the node-local mirror where one is reachable, so an agent seat
# with no GitHub credentials still gets it, and from GitHub otherwise (that
# repo is private: only the operator's machines can reach it there).

# The s0u pin: a branch, tag or commit of sovera1gn-n0des. S0U_REF overrides it.
s0u_ref := env("S0U_REF", "dev")
s0u_mirror := "file:///var/devops/s0n/projects/sovera1gn-n0des"
s0u_github := "git@github.com:deas/sovera1gn-n0des.git"

# Install the pinned s0u and run its home playbook over this home
provision *args:
  #!/usr/bin/env bash
  set -euo pipefail
  cd "$HOME"
  # A shell opened inside a project carries that project's Ansible settings.
  unset ANSIBLE_CONFIG ANSIBLE_INVENTORY ANSIBLE_VAULT_PASSWORD_FILE ANSIBLE_ROLES_PATH
  repo="{{s0u_github}}"
  git ls-remote "{{s0u_mirror}}" HEAD >/dev/null 2>&1 && repo="{{s0u_mirror}}"
  export ANSIBLE_COLLECTIONS_PATH="$HOME/.local/share/s0u/collections"
  # Only s0u's own runtime (config/mise/conf.d/s0u.toml): from $HOME a bare
  # `mise exec` installs every missing tool of the seat, so one failing tool
  # (a trust-policy refusal, 2026-12-01) would block provisioning.
  mise install --quiet uv pipx:ansible-core
  export MISE_EXEC_AUTO_INSTALL=false
  echo "provision: s0u {{s0u_ref}} from $repo"
  mise exec -- ansible-galaxy collection install --force -p "$ANSIBLE_COLLECTIONS_PATH" \
    "git+$repo#/ansible_collections/sovera1gn/us3rs/,{{s0u_ref}}" >/dev/null
  mise exec -- ansible-playbook -i localhost, sovera1gn.us3rs.home {{args}}
  # What s0u does not reach: Worktrunk's plugin for the other agents and its
  # nushell wrapper, and backlog's bash completion. A failure there is reported,
  # it does not fail the provision.
  "{{just_executable()}}" --justfile "{{justfile()}}" wt-agents \
    || echo "provision: wt-agents failed (run \`just wt-agents\`)" >&2
  "{{just_executable()}}" --justfile "{{justfile()}}" wt-nu \
    || echo "provision: wt-nu failed (run \`just wt-nu\`)" >&2
  "{{just_executable()}}" --justfile "{{justfile()}}" backlog-completion \
    || echo "provision: backlog-completion failed (run \`just backlog-completion\`)" >&2

# The upgrade sweep: what `provision` installs but never moves, because nothing
# here pins it. The agent skills that track a branch (`asm update`), every
# installed Claude Code plugin, Worktrunk's plugin for the other agents
# (`wt-agents refresh`) and its nushell wrapper (`wt-nu`), and the hermes gateway, which upgrades itself
# (`hermes update`: snapshot, rollback, config migration, restart). Tools are
# not swept: the mise pins are this repo's, so bumping one is an edit here.
# Each step probes for its tool and one failing step does not stop the next.

# Move the skills, Claude Code plugins and hermes to their newest versions
upgrade:
  #!/usr/bin/env bash
  set -uo pipefail
  cd "$HOME"
  failed=()
  if command -v asm >/dev/null; then
    echo "upgrade: agent skills (asm update)"
    out="$(asm update --yes --json)" && [ "$(jq -r '.summary.failed // 0' <<<"$out")" = 0 ] \
      || failed+=(skills)
    jq -r '"  updated: \(.summary.updated // 0), failed: \(.summary.failed // 0)"' <<<"$out" 2>/dev/null
  else
    echo "upgrade: no asm, skills skipped"
  fi
  plugins="$HOME/.claude/plugins/installed_plugins.json"
  if command -v claude >/dev/null && [ -f "$plugins" ]; then
    for p in $(jq -r '.plugins // {} | keys[]' "$plugins"); do
      echo "upgrade: plugin $p"
      claude plugin update "$p" || failed+=("plugin $p")
    done
  else
    echo "upgrade: no claude or no installed plugins, plugins skipped"
  fi
  echo "upgrade: worktrunk plugins of the other agents"
  "{{just_executable()}}" --justfile "{{justfile()}}" wt-agents refresh || failed+=(wt-agents)
  echo "upgrade: worktrunk nushell wrapper"
  "{{just_executable()}}" --justfile "{{justfile()}}" wt-nu || failed+=(wt-nu)
  if [ -x "$HOME/.local/bin/hermes" ]; then
    if "$HOME/.local/bin/hermes" update --check | grep -q 'Up to date'; then
      echo "upgrade: hermes is up to date"
    else
      echo "upgrade: hermes update"
      "$HOME/.local/bin/hermes" update --yes || failed+=(hermes)
    fi
  fi
  # The playwright MCP pin is ours to bump, so this only reports drift.
  current="$(mise current npm:@playwright/mcp 2>/dev/null)"
  if [ -n "$current" ]; then
    latest="$(mise latest npm:@playwright/mcp 2>/dev/null)"
    [ -z "$latest" ] || [ "$latest" = "$current" ] \
      || echo "upgrade: playwright MCP is pinned at $current, $latest is published (bump it here)"
  fi
  [ ${#failed[@]} -eq 0 ] || { echo "upgrade: failed: ${failed[*]}" >&2; exit 1; }

# --- nix: user-scoped packages -----------------------------------------------
# The sibling of the mise tool set. The DECLARATION is config/nix/env: a flake
# plus pkgs.d/ fragments that rcm layers by the same tags as everything else,
# composing them into ~/.config/nix/env/pkgs.d. These recipes MATERIALIZE that
# into the user's default nix profile as one buildEnv entry, so dropping a
# package removes it.
#
# Why the build dir: rcm delivers files as absolute symlinks, and nix resolves
# a symlink found inside its store copy of a flake against THAT COPY, so a
# symlinked flake.nix fails ("path '/nix/store/...-source/home/...' does not
# exist"). So the recipe copies the flake, the lock and the composed fragments
# into ~/.local/state/dotfiles/nix-env and installs from there — real files,
# pure evaluation, rcm still the thing that decided which layers apply.
# Timestamps are preserved so an unchanged set re-resolves to the same flake.
#
# Deliberately NOT chained into rcm-sync: that recipe must stay fast and
# non-interactive for provisioning, and this one builds and fetches. Nix is a
# per-node grant, not a given — a machine without it skips cleanly.

# Materialize the declared nix package set into this user's profile
nix-sync:
  #!/usr/bin/env bash
  set -euo pipefail
  command -v nix >/dev/null || { echo "nix-sync: no nix on this machine — nothing to do"; exit 0; }
  src="{{repo}}/config/nix/env"
  frags="$HOME/.config/nix/env/pkgs.d"
  build="$HOME/.local/state/dotfiles/nix-env"
  [ -d "$frags" ] || { echo "nix-sync: $frags missing — run 'just rcm-sync' first" >&2; exit 1; }
  rm -rf "$build"
  mkdir -p "$build/pkgs.d"
  cp -p "$src/flake.nix" "$src/flake.lock" "$build/"
  # -L dereferences rcm's symlinks into real files; -p keeps the source mtimes
  # so an unchanged declaration does not look like a new flake every run.
  cp -pL "$frags"/*.nix "$build/pkgs.d/"
  # Directory mtimes are what nix reads as the flake's lastModified, and mkdir
  # made them "now" — without this every run reports an upgrade to an identical
  # narHash. Stamp them from the newest declaration instead.
  newest="$(ls -t "$build/flake.nix" "$build/pkgs.d"/*.nix | head -n1)"
  touch -r "$newest" "$build/pkgs.d" "$build"
  # --no-write-lock-file: the lock is the repo's, bumped by `just nix-update`
  # alone, never as a side effect of a sync.
  ref="path:$build"
  element() { nix profile list --json | jq -r --arg url "$1" '.elements | to_entries[] | select(.value.originalUrl == $url) | .key' | head -n1; }
  # One-time migration: the env used to be provisioned to ~/.config/nix/env and
  # installed from there. That element can no longer upgrade (its flake is gone),
  # so it would pin stale packages on PATH forever. Undo with `nix profile rollback`.
  legacy="$(element "path:$HOME/.config/nix/env")"
  if [ -n "$legacy" ]; then
    echo "nix-sync: removing the superseded profile entry '$legacy' (was: ~/.config/nix/env)"
    nix profile remove "$legacy"
  fi
  name="$(element "$ref")"
  if [ -n "$name" ]; then
    nix profile upgrade --no-write-lock-file "$name"
  else
    nix profile install --no-write-lock-file "$ref"
  fi
  echo "nix-sync: layers applied: $(nix eval --json "$ref#fragments" | jq -r 'join(", ")')"

# Bump the nixpkgs pin (commit the lock), then materialize it
nix-update:
  # `path:` explicitly, never a bare path: this flake lives INSIDE a git repo,
  # and a bare path makes nix auto-detect git and see only TRACKED files — on a
  # fresh checkout of these files that is an error, and after an edit it would
  # read the committed version rather than the one in front of you.
  nix flake update --flake "path:{{repo}}/config/nix/env"
  @just nix-sync

# --- Central Copy: Shared Scripts for every account of a machine -----------
# CONTEXT.md "Central scripts", docs/adr/0001. One maintainer account keeps a
# clone in central_src and links the allowlisted Scripts (misc/shared-scripts)
# into central_bin, which a profile.d snippet puts LAST on the PATH of every
# non-root login shell. A Seat's own ~/.local/bin comes first, so for a Seat
# the Central Copy is only a fallback; that is by design.
#
#   sudo-capable admin:  just central-setup devops
#   the maintainer:      git -C /opt/dotfiles pull --ff-only && just -f /opt/dotfiles/justfile central-sync
#
# The paths and sudo are just variables, so a run as a plain user can point
# them elsewhere: just sudo= central_src=… central_bin=… central_profiled=… central-setup "$(id -un)"
central_src := "/opt/dotfiles"
central_bin := "/opt/dotfiles-bin"
# zz-: /etc/profile runs profile.d in glob order, and a later snippet that
# appends (Arch: perlbin.sh) would otherwise land after the Central Copy.
central_profiled := "/etc/profile.d/zz-dotfiles-central.sh"
sudo := "sudo"

# Create the Central Copy's directories for a maintainer and put it on PATH (root steps only)
central-setup maintainer="devops":
  #!/usr/bin/env bash
  set -euo pipefail
  m="{{maintainer}}"
  id -u "$m" >/dev/null 2>&1 || { echo "central-setup: no account '$m'" >&2; exit 1; }
  # The owner of the two directories is the record of who the maintainer is.
  # A different owner is someone else's Central Copy: never take it over.
  for d in "{{central_src}}" "{{central_bin}}"; do
    if [ -e "$d" ]; then
      owner="$(stat -c %U -- "$d")"
      [ "$owner" = "$m" ] || { echo "central-setup: $d belongs to $owner, not $m (run central-teardown first)" >&2; exit 1; }
    fi
  done
  {{sudo}} install -d -m 755 -o "$m" -g "$(id -gn "$m")" "{{central_src}}" "{{central_bin}}"
  snippet="$(mktemp)"; trap 'rm -f "$snippet"' EXIT
  cat >"$snippet" <<'SNIPPET'
  # Installed by the dotfiles repo's `just central-setup`: the Central Copy of
  # Shared Scripts, LAST on PATH so anything else wins. Not for root.
  if [ "$(id -u)" -ne 0 ]; then
    case ":$PATH:" in
      *:"{{central_bin}}":*) ;;
      *) PATH="$PATH:{{central_bin}}" ;;
    esac
  fi
  SNIPPET
  if cmp -s "$snippet" "{{central_profiled}}"; then
    echo "central-setup: {{central_profiled}} unchanged"
  else
    {{sudo}} install -m 644 "$snippet" "{{central_profiled}}"
    echo "central-setup: wrote {{central_profiled}}"
  fi
  echo "central-setup: {{central_src}} and {{central_bin}} belong to $m"
  [ -e "{{central_src}}/.git" ] || echo "central-setup: next, as $m: git clone <this repo> {{central_src}} && just -f {{central_src}}/justfile central-sync"

# Rebuild the Central Copy's links from the allowlist (run as the maintainer, in the central clone)
central-sync:
  #!/usr/bin/env bash
  set -euo pipefail
  src="$(realpath -- "{{central_src}}")"; bin="{{central_bin}}"
  # Links into a Seat's own checkout would serve unmerged work and point into a
  # home other accounts cannot read: only the central clone may feed the copy.
  [ "{{repo}}" = "$src" ] || { echo "central-sync: run it from the central clone: just -f {{central_src}}/justfile central-sync" >&2; exit 1; }
  [ "$(stat -c %U -- "$bin")" = "$(id -un)" ] || { echo "central-sync: $bin belongs to $(stat -c %U -- "$bin"), run this as that account" >&2; exit 1; }
  # Tiers, first match wins: this host, this machine's profile as rcrc
  # detects it (the last tag it sets), then the untagged root. Never a user tier.
  profile="$(HOME=/nonexistent; . "$src/rcrc"; set -- $TAGS; eval echo "\${$#}")"
  tiers=("host-$(uname -n)" "tag-$profile" ".")
  declare -A want=()
  while IFS= read -r name; do
    name="${name%%#*}"; name="${name//[[:space:]]/}"
    [ -n "$name" ] || continue
    case "$name" in */*|.|..) echo "central-sync: '$name' is not a Script name" >&2; exit 1 ;; esac
    target=""
    for t in "${tiers[@]}"; do
      f="$src/$t/local/bin/$name"; f="${f/\/.\//\/}"
      if [ -f "$f" ]; then target="$f"; break; fi
    done
    [ -n "$target" ] || { echo "central-sync: $name is in no tier (${tiers[*]})" >&2; exit 1; }
    [ -x "$target" ] || { echo "central-sync: $target is not executable, so not a Script" >&2; exit 1; }
    want[$name]="$target"
  done <"$src/misc/shared-scripts"
  # Remove first what is no longer wanted; anything but a link is not ours.
  for e in "$bin"/* "$bin"/.[!.]*; do
    [ -e "$e" ] || [ -L "$e" ] || continue
    [ -L "$e" ] || { echo "central-sync: $e is not a link, leaving it and stopping" >&2; exit 1; }
    n="${e##*/}"
    [ -n "${want[$n]+x}" ] && [ "$(readlink -- "$e")" = "${want[$n]}" ] && continue
    rm -- "$e"
  done
  for n in "${!want[@]}"; do
    [ -L "$bin/$n" ] || { ln -s -- "${want[$n]}" "$bin/$n"; echo "central-sync: $n -> ${want[$n]}"; }
  done
  echo "central-sync: profile $profile, ${#want[@]} Shared Script(s) in $bin"

# Remove the Central Copy: both directories and the profile.d snippet
[confirm("Remove the central clone, its links and the profile.d snippet?")]
central-teardown:
  #!/usr/bin/env bash
  set -euo pipefail
  # Out of the clone first: run from the central justfile, the clone is this
  # recipe's working directory.
  cd /
  {{sudo}} rm -rf -- "{{central_bin}}" "{{central_src}}"
  {{sudo}} rm -f -- "{{central_profiled}}"
  echo "central-teardown: removed {{central_src}}, {{central_bin}} and {{central_profiled}}"

# --- browser-harness ---------------------------------------------------------
# The agent skill is GENERATED by the installed CLI (`browser-harness skill`
# prints the SKILL.md that ships inside the package), so it cannot be a file this
# repo carries — and ~/.claude/skills is not rcm-managed. Hence a recipe: re-run
# it after the tool upgrades, or the agent keeps reading last version's workflow.
#
# Deliberately NOT chained into rcm-sync, for the same reason nix-sync isn't:
# that recipe must stay fast and non-interactive for provisioning.

# Regenerate the browser-harness agent skill from the installed CLI
browser-harness-skill:
  #!/usr/bin/env bash
  set -euo pipefail
  command -v browser-harness >/dev/null || {
    echo "browser-harness-skill: no browser-harness on PATH — run 'mise install' first" >&2
    exit 1
  }
  dir="$HOME/.claude/skills/browser-harness"
  mkdir -p "$dir"
  browser-harness skill > "$dir/SKILL.md"
  echo "wrote $dir/SKILL.md ($(wc -l < "$dir/SKILL.md") lines)"

# --- gwscli ------------------------------------------------------------------
# Same shape: the skill ships only inside the `gwscli` binary, with no repo asm
# could install it from. The binary updates itself daily, so re-run this now
# and then. The directories are the ones asm gives the gws-* skills.

# Install the gwscli agent skill from the installed CLI
gwscli-skill:
  #!/usr/bin/env bash
  set -euo pipefail
  command -v gwscli >/dev/null || {
    echo "gwscli-skill: no gwscli on PATH — run 'mise install' first" >&2
    exit 1
  }
  for dir in "$HOME/.claude/skills" "$HOME/.config/opencode/skills" "$HOME/.pi/skills"; do
    mkdir -p "$dir"
    gwscli skills install --overwrite --dir "$dir"
  done
