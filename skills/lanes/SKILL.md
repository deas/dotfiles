---
name: lanes
description: Lanes, the rules for working in your own worktree of a repo and handing the work back. Read before you change or commit anything when your working directory is under `.agents/worktrees/`, or the repo has a `.lane` file or a "Lanes" section; also when another agent works on the repo, when running `lane` or `wt`, or when adding Lane support to a repo.
---

# Lanes

A **Lane** is one agent's isolated place to work on one branch of one repo:
its own working copy and its own names for whatever it runs. The **Main
checkout** is the repo's one working copy that belongs to the human.

## The rules

- The Main checkout belongs to the human. An agent works in it only while it
  is the only agent on that repo. Any further agent gets a Lane.
- One agent, one Lane, one branch. Two Lanes never share a branch, a working
  copy or a running service.
- A Lane hands its work back as a pushed branch and a pull request, or, where
  it may not push, as a local commit that the operator pushes. It never pushes
  the main or base branch. The operator merges into that branch and then
  removes the Lane; a Lane never merges.
- Other user accounts on the machine may run the same repo, and you can't
  see them. They share its ports, `/tmp` and memory with you. Stop what you
  started when you hand work back, and treat a held port as someone else's.
- A Lane runs recipes that act on live systems (pulls from or restarts on a
  live host, applies to production state) only when a human tells it to.
  Lanes isolate the local copy, not remote targets: remote state locking,
  Lab targets and Scope notes still apply.

## Working in a Lane

1. **Decide where to work.** `lane ls <repo>` lists the repo's Lanes. When
   another agent works on the repo, in its Main checkout or a Lane, make your
   own Lane.
2. **Make the Lane.** `lane new <repo> <name>` (`<repo>` is a directory name
   under `~/projects` or a path, such as `~/dotfiles`; `<name>` is lower-case
   letters, digits and dashes). It prints the Lane's path as its last line;
   work there. `wt switch --create feature-<name>` makes the same Lane and
   moves the shell into it.
3. **Read the repo's "Lanes" section** in its `AGENTS.md` (or `CLAUDE.md`).
   It holds what is particular to the repo: the base branch, whether more
   than one Lane may run at once, ports, the files a Lane gets, setup and
   teardown, and the recipes that never run from a Lane. A repo without the
   section gets a plain worktree and nothing more.
4. **Run services through `lane compose`**, which names the compose project
   after the Lane, and find a published port with
   `lane compose port <service> <port>`. Plain `docker compose` in a Lane
   falls back to the file's `name:` or the directory name, and can collide
   with the Main checkout or another repo's Lane. Use the repo's own recipes
   where it has them; they pass the project name already.
5. **Hand the work back** as the rules say. Stop what you started, and
   leave removal to the operator.

## What a Lane is

- **Where:** `.agents/worktrees/<repo>/<lane>` under the directory that holds
  the checkouts (usually `~/projects`). That puts it outside every checkout,
  so it inherits no config, `.env` or agent instructions from the Main
  checkout. The global gitignore ignores `.agents/worktrees/`, not all of
  `.agents/`: some repos track `.agents/` itself, for skills.
- **Branch:** `feature-<lane>`, created from the main branch, or from the
  base branch the repo's `.lane` names.
- **Identity:** the repo and Lane names come from the Lane's path each time
  they are used. They are never exported into the shell, so a command run
  from one Lane's shell can't act on another Lane.
- **Runtime names:** the compose project is `<repo>-<lane>` (just `<repo>`
  in the Main checkout), and container, volume and network names follow from
  it. `lane project` prints it for the current directory.
- **Ports:** host ports are shared by every account on the machine, so no
  checkout fixes one, and that includes the Main checkout. Services publish
  on ports the daemon picks (`127.0.0.1::<port>`), which you look up with
  `lane compose port <service> <port>`. An app that stores its own URL,
  such as WordPress, picks one free port per checkout before its first start
  and keeps it. If that port is held, the start refuses and names the recipe
  that picks a new one. The per-repo contract has the details.

## Further reference

- [`references/lane-command.md`](references/lane-command.md): every `lane`
  subcommand, removal and pruning, the Claude Code hooks, and how Worktrunk
  (`wt`) drives Lanes. Read it when a `lane` or `wt` command refuses, when a
  Lane is left behind, or when changing the tooling.
- [`references/per-repo-contract.md`](references/per-repo-contract.md): what
  a repo provides to support Lanes, and the shape of its "Lanes" section.
  Read it when adding or changing Lane support in a repo.
