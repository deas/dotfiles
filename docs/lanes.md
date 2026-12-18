# Lanes: concurrent agents on one repo

The process behind the `lane` command (`local/bin/lane`) and its hooks, for
every repo where more than one agent may work at a time. A repo's own agent
doc states only its deltas (see "Per-repo contract" below). The terms
**Lane** and **Main checkout** are in [`CONTEXT.md`](../CONTEXT.md).

## The rules

- The Main checkout belongs to the human. An agent works in it only while it
  is the only agent on that repo. Any further agent gets a Lane.
- One agent, one Lane, one branch. Two Lanes never share a branch, a working
  copy or a running service.
- A Lane hands its work back as a pushed branch and PR, or as a local commit
  the operator pushes where the bot cannot push. A Lane never merges into the
  main branch. The operator merges and then removes the Lane.
- A Lane never runs recipes that act on live systems (pulls from or
  restarts on a live host, applies to production state) unless a human tells
  it to. Remote targets are not made safe by Lanes. Remote state locking, Lab
  targets and Scope notes still apply.

## What a Lane is

- **Where:** `.agents/worktrees/<repo>/<lane>` under the directory that holds
  the checkouts (usually `~/projects`). That puts it outside every checkout,
  so it inherits no config, `.env` or agent instructions from the Main
  checkout. The global gitignore ignores `.agents/worktrees/`, not all of
  `.agents/`: some repos track `.agents/` itself, for skills.
- **Branch:** `feature-<lane>`, created from the main branch, or from the
  base branch the repo's `.lane` names (see the per-repo contract).
- **Identity:** the repo and Lane names come from the Lane's path each time
  they are used. They are never exported into the shell, so a command run
  from one Lane's shell can't act on another Lane.
- **Runtime names:** the compose project is `<repo>-<lane>` (just `<repo>`
  in the Main checkout), and container, volume and network names follow from
  it. `lane project` prints it for the current directory.
- **Ports:** services publish on ports the daemon picks (`127.0.0.1::<port>`)
  and are looked up with `lane compose port <service> <port>`. An app that
  stores its own URL, such as WordPress, can't follow a port that changes on
  every recreate: its `lane-setup` picks one free port once and keeps it for
  the Lane's life.

## The `lane` command

It is home-level: rcm links `local/bin/lane` from this repo into
`~/.local/bin/`.

- `lane new <repo> <name>` creates the Lane, copies the repo's listed
  untracked files, runs the repo's setup, and prints the path.
- `lane ls` lists Lanes with repo, branch and whether each is merged, clean
  and pushed.
- `lane rm <repo> <name>` runs the repo's teardown and removes containers,
  volumes, networks, the worktree and the branch. It refuses uncommitted,
  unpushed or unmerged work. Work counts as safe once the branch is in the
  main branch, locally or on origin. A squash-merged PR doesn't count, so
  the operator removes that Lane by hand.
- `lane prune [-n]` runs `lane rm` on every Lane it would allow, except one
  that may still be in use: a process works in it, or a file in it changed
  within the last hour (`--min-age`). It says why each other Lane stays.
- `lane setup [--base <branch>] [<dir>]` copies the listed untracked files
  into a Lane another tool made and runs the repo's setup there. It first
  refuses a Lane whose name, or branch without `feature-`, breaks `lane new`'s
  rule (lower-case letters, digits and dashes), since repos build names from
  them.
- `lane teardown [<dir>]` runs the repo's teardown and removes the Lane's
  containers, volumes and networks, leaving the worktree and branch to that
  tool.
- `lane project [<dir>]` prints the compose project name of the checkout
  holding `<dir>`, derived from its path at each call.
- `lane compose <args>` is `docker compose -p "$(lane project)" <args>`.
  Before `up`, `start`, `restart` or `run` it makes the single-runtime check
  below: it refuses while another Lane or the Main checkout runs a container
  on a fixed host port or container name from the compose config, and names
  the holder.

Claude Code's `WorktreeCreate` and `WorktreeRemove` hooks call the same
command through `lane-claude-hook`, which `just claude-lane-hooks` in this
repo registers in `~/.claude/settings.json`. This covers `--worktree`,
background sessions and subagents with worktree isolation. When a session
ends, its Lane is removed only if merged and clean. Otherwise it waits for
the operator. Claude Code runs the remove hook only when an interactive
session exits, never for a finished subagent or a headless `claude -p`
run, so their Lanes stay until the operator runs `lane rm` or `lane prune`;
`lane ls` shows them.

Worktrunk (`wt`) makes and removes the same Lanes, through `lane`. Its
user config, `~/.config/worktrunk/config.toml` from this repo
(`config/worktrunk/config.toml`), puts its
worktrees at the Lane path and runs `lane setup` from its pre-start hook
and `lane teardown` from its pre-remove hook. So `wt switch --create
feature-x` gives the Lane `lane new <repo> x` gives, and a refusing
teardown keeps the Lane under `wt remove` as under `lane rm`. User hooks
need no approval, so a repo ships no `.config/wt.toml`.

`wt` cuts new branches from its default branch, a per-clone git setting.
Where `wt` is installed, `lane` keeps `worktrunk.default-branch` at the
base a `.lane` names. `lane setup` refuses a Lane that `wt` cut before that
was set, and names the `wt remove -D` that clears it.

`wt remove` runs in the background: it returns before a slow teardown,
such as a compose down, has finished, unless it is given `--foreground`.

What stays with `lane`: the compose project name, `lane compose` and its
single-runtime check, and the report on whether unmerged work is pushed.
Ports a Lane keeps come from the repo's own `lane-setup`, which runs under
either tool. `wt` adds its list and `wt switch -x claude`.

`wt switch` also moves the shell into the Lane, which `lane new` cannot: it
only prints the path. For that `wt` must be the shell function that
Worktrunk's shell integration defines, not the binary. This repo loads it
in bash on nodes and zsh on workstations from their own rc files, never by
`wt config shell install`, which would edit the seeded `~/.bashrc`. For
nushell, `just wt-nu` (run by `provision` and `upgrade`) writes `wt`'s
generated wrapper to nu's vendor autoload directory.
`wt config show` says whether it is active. `git wt` and a path to the
binary skip the function, and the shell stays where it is.

## Per-repo contract

A repo that supports Lanes provides:

1. **`lane-setup` and `lane-teardown`** as targets or tasks in the tool the
   repo already uses (make, just, mise). No-ops are fine.
   - Setup regenerates whatever can be regenerated (`.env` from its
     generator, virtualenvs, vendored dependencies). No `mise trust` is
     needed: a config trusted in the Main checkout is trusted in its
     worktrees too.
   - Teardown stops what setup started.
2. **`.worktreeinclude`** at the root, in gitignore syntax. It lists the
   gitignored files that can't be regenerated, such as a hand-made
   `override.env`. They are copied from the Main checkout, never linked. The one exception
   is a symlink that doesn't resolve on the host (it may point into a
   container), which is copied as the link.
3. **`.lane`**, only where Lanes branch off something other than the main
   branch (feature-* → dev → main). It is committed, in git-config syntax:
   `[lane]` then `base = dev`. Lanes are cut from that branch, and `lane rm`
   counts work as merged once it is in that branch.
4. **A "Lanes" section** in the repo's agent doc, stating:
   - which isolation the repo uses, if heavier than a worktree;
   - whether it is **multi-runtime** (ephemeral ports, any number of running
     Lanes) or **single-runtime** (a fixed port or endpoint, so one running
     Lane at a time). Before a single-runtime Lane starts, its runtime checks
     the fixed container names or ports. If another Lane holds them, it
     refuses and names that Lane. There are no lock files.
   - anything else particular to the repo.

Compose files in multi-runtime repos don't hard-code container names or
host ports. The repo's recipes pass the project name to compose (`-p`, which
wins over a `name:` in the file), taken from `lane project` or derived from
the path the same way, so the same recipe works in the Main checkout and in
every Lane. Plain `docker compose` in a Lane falls back to the file's
`name:` or the directory name, and can collide with the Main checkout or
another repo's Lane.
