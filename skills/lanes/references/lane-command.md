# The `lane` command, its hooks and Worktrunk

`lane` is home-level: rcm links `local/bin/lane` from the dotfiles
(`~/dotfiles`) into `~/.local/bin/`. `lane --help` prints its usage.

## Subcommands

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
  (see [`per-repo-contract.md`](per-repo-contract.md)): it refuses while
  another Lane or the Main checkout runs a container on a fixed host port or
  container name from the compose config, and names the holder. It sees
  only this account's daemon, so it can't find a holder in another account.

## Claude Code hooks

Claude Code's `WorktreeCreate` and `WorktreeRemove` hooks call the same
command through `lane-claude-hook`, which `just claude-lane-hooks` in the
dotfiles registers in `~/.claude/settings.json`. This covers `--worktree`,
background sessions and subagents with worktree isolation. When a session
ends, its Lane is removed only if merged and clean. Otherwise it waits for
the operator. Claude Code runs the remove hook only when an interactive
session exits, never for a finished subagent or a headless `claude -p`
run, so their Lanes stay until the operator runs `lane rm` or `lane prune`;
`lane ls` shows them.

## Worktrunk (`wt`)

Worktrunk makes and removes the same Lanes, through `lane`. Its user config,
`~/.config/worktrunk/config.toml` from the dotfiles
(`config/worktrunk/config.toml`), puts its worktrees at the Lane path and
runs `lane setup` from its pre-start hook and `lane teardown` from its
pre-remove hook. So `wt switch --create feature-x` gives the Lane
`lane new <repo> x` gives, and a refusing teardown keeps the Lane under
`wt remove` as under `lane rm`. User hooks need no approval, so a repo ships
no `.config/wt.toml`.

`wt` cuts new branches from its default branch, a per-clone git setting.
Where `wt` is installed, `lane` keeps `worktrunk.default-branch` at the
base a `.lane` names. `lane setup` refuses a Lane that `wt` cut before that
was set, and names the `wt remove -D` that clears it.

`wt remove` runs in the background: it returns before a slow teardown,
such as a compose down, has finished, unless it is given `--foreground`.

What stays with `lane`: the compose project name, `lane compose` and its
single-runtime check, and the report on whether unmerged work is pushed.
Ports a checkout keeps come from the repo's own recipes, which run under
either tool. `wt` adds its list and `wt switch -x claude`.

`wt switch` also moves the shell into the Lane, which `lane new` cannot: it
only prints the path. For that `wt` must be the shell function that
Worktrunk's shell integration defines, not the binary. The dotfiles load it
in bash on nodes and zsh on workstations from their own rc files, never by
`wt config shell install`, which would edit the seeded `~/.bashrc`. For
nushell, `just wt-nu` (run by `provision` and `upgrade`) writes `wt`'s
generated wrapper to nu's vendor autoload directory.
`wt config show` says whether it is active. `git wt` and a path to the
binary skip the function, and the shell stays where it is.
