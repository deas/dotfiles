# Per-repo contract

What a repo provides so that Lanes work in it. Everything here is an
interface the tools read: a repo carries these files and recipes, and never
depends on `lane`, the Lane root or this skill. Each piece also works by hand
or under any other worktree tool.

## What the repo provides

1. **`lane-setup` and `lane-teardown`** as targets or tasks in the tool the
   repo already uses (just, make, mise; `lane` tries them in that order).
   No-ops are fine, and a repo without them simply gets none.
   - Setup regenerates whatever can be regenerated (`.env` from its
     generator, virtualenvs, vendored dependencies). No `mise trust` is
     needed: a config trusted in the Main checkout is trusted in its
     worktrees too.
   - Teardown stops what setup started.
2. **`.worktreeinclude`** at the root, in gitignore syntax. It lists the
   gitignored files that can't be regenerated, such as a hand-made
   `override.env`. They are copied from the Main checkout, never linked. The
   one exception is a symlink that doesn't resolve on the host (it may point
   into a container), which is copied as the link.
3. **`.lane`**, only where Lanes branch off something other than the main
   branch (feature-* → dev → main). It is committed, in git-config syntax:
   `[lane]` then `base = dev`. Lanes are cut from that branch, and `lane rm`
   counts work as merged once it is in that branch.
4. **A "Lanes" section** in the repo's agent doc (`AGENTS.md`, or
   `CLAUDE.md` where that is the guide). Its shape is below.

## Multi-runtime and single-runtime

- **Multi-runtime:** ephemeral ports, any number of running Lanes.
- **Single-runtime:** a fixed port, container name or endpoint, so one
  running Lane at a time. Before a single-runtime Lane starts, its runtime
  checks the fixed container names or ports. If another Lane holds them, it
  refuses and names that Lane. There are no lock files.

Compose files in multi-runtime repos don't hard-code container names or
host ports. The repo's recipes pass the project name to compose (`-p`, which
wins over a `name:` in the file), taken from `lane project` or derived from
the path the same way, so the same recipe works in the Main checkout and in
every Lane. Plain `docker compose` in a Lane falls back to the file's
`name:` or the directory name, and can collide with the Main checkout or
another repo's Lane.

## The "Lanes" section

The section stands alone: a reader with plain `git worktree`, Claude Code's
`--worktree` or `wt`, and no `lane`, finds there everything the repo needs
them to know.

- The heading is `## Lanes`, so this skill and its readers find it.
- It opens with this sentence, adapted only in grammar:

  > A Lane is one agent's own git worktree and branch of this repo; the
  > human keeps the main checkout and merges what a Lane hands back.

- Then the repo's own facts, each one true without `lane`:
  - the base branch, when `.lane` names one;
  - multi-runtime or single-runtime, and what is fixed (ports, names, a
    cluster, a state file);
  - which isolation the repo needs, if heavier than a worktree;
  - the files a Lane gets from the Main checkout and the ones it never gets;
  - what `lane-setup` and `lane-teardown` do, or that there are none;
  - the recipes that never run from a Lane unless a human says so: anything
    that reads from or acts on a live system;
  - anything else particular to the repo.
- Every pointer in it stays inside the repo. The rules above live in this
  skill, the Lane root and the `lane` command belong to the home, and the
  section names neither.
