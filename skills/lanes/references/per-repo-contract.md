# Per-repo contract

What a repo provides so that Lanes work in it. Everything here is an
interface the tools read: a repo carries these files and recipes, and never
depends on `lane`, the Lane root or this skill. Each piece also works by hand
or under any other worktree tool.

## Other copies run beside yours

Assume other copies of the repo run on the same machine at the same time:
the Main checkout, other Lanes, and checkouts in other user accounts that
you can't see. Everything a repo runs falls into one of two scopes.

- **Per account:** names on the account's own container daemon (compose
  project, container, volume, network), clusters, and files under `$HOME`.
  Only the Main checkout and the Lanes of one account share them. The repo
  keeps them apart by deriving names from the checkout's path, as described
  under "Multi-runtime and single-runtime" below.
- **Per machine:** host ports, paths in shared writable directories (`/tmp`,
  `/dev/shm`), memory, CPU and VM capacity. Every account shares them, and
  no account can see who holds one. A repo fixes none of them, and that
  includes the Main checkout:
  - **Ports.** A service publishes on a port the daemon picks
    (`127.0.0.1::<port>`) on every start. An app that stores its own URL,
    such as WordPress, can't follow a port that changes. Each checkout of
    such a repo picks a free port once, before its first start, stores it in
    a gitignored file, and reuses it after that.
  - **A held port.** When a stored port is taken, the start refuses. It
    names the port and the recipe that picks a new one. Picking a new port
    is always a deliberate step, because the app's stored URL has to move
    with the port.
  - **Paths.** Sockets, locks and scratch files go under `$XDG_RUNTIME_DIR`
    or inside the checkout.
  - **Capacity.** Teardown stops what setup started, and an agent stops its
    stack when it hands work back.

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
   into a container), which is copied as the link. A stored port is never
   listed, because each checkout picks its own.
3. **`.lane`**, only where Lanes branch off something other than the main
   branch (feature-* → dev → main). It is committed, in git-config syntax:
   `[lane]` then `base = dev`. Lanes are cut from that branch, and `lane rm`
   counts work as merged once it is in that branch.
4. **A "Lanes" section** in the repo's agent doc (`AGENTS.md`, or
   `CLAUDE.md` where that is the guide). Its shape is below.

## Multi-runtime and single-runtime

- **Multi-runtime:** any number of copies run at once.
- **Single-runtime:** something per account is fixed, such as a cluster
  name, a container name or a state file, so one copy per account runs at a
  time. Before a single-runtime Lane starts, its runtime checks the fixed
  names. If another Lane holds them, it refuses and names that Lane. There
  are no lock files. A fixed host port never makes a repo single-runtime,
  because the holder may be in another account. It breaks the contract
  instead.

Compose files don't hard-code host ports, and in multi-runtime repos they
don't hard-code container names either. The repo's recipes pass the project
name to compose (`-p`, which wins over a `name:` in the file). They take it
from `lane project`, or derive it from the path the same way, so the same
recipe works in the Main checkout and in every Lane. Plain `docker compose`
in a Lane falls back to the file's `name:` or the directory name, and can
collide with the Main checkout or another repo's Lane.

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
  - multi-runtime or single-runtime, and what is fixed per account (names,
    a cluster, a state file);
  - what the repo publishes per machine, normally no fixed port or path,
    and how a checkout gets its ports;
  - which isolation the repo needs, if heavier than a worktree;
  - the files a Lane gets from the Main checkout and the ones it never gets;
  - what `lane-setup` and `lane-teardown` do, or that there are none;
  - the recipes that never run from a Lane unless a human says so: anything
    that reads from or acts on a live system;
  - anything else particular to the repo.
- Every pointer in it stays inside the repo. The rules above live in this
  skill, while the Lane root and the `lane` command belong to the home.
  The section names neither.
