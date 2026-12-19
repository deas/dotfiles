# Dotfiles

Personal tooling and configuration. Terms below belong to the tools that model
a domain of their own; general dotfiles/rcm vocabulary lives in `AGENTS.md`.

## Language

### Lanes (`lane`)

**Lane**:
One agent's isolated place to work on one branch of one repo: its own
working copy and its own names for whatever it runs. Two Lanes never share
a branch, a working copy or a running service, and a Lane never merges into
the main branch itself. See the [`lanes` skill](./skills/lanes/SKILL.md).

**Main checkout**:
The one working copy of a repo that belongs to the human. An agent works in
it only while it is the only agent on that repo; any further agent gets a
Lane.
_Avoid_: primary worktree, home checkout

### Transcripts (`vtt2md`)

**Transcript**:
A WebVTT file recording who said what, and when, during a call.
_Avoid_: subtitles, captions, VTT (as a noun for the content)

**Cue**:
One timed block of a Transcript: a start, an end, and text, optionally tagged with a Speaker.
_Avoid_: line, segment, caption

**Speaker**:
The person a Cue is attributed to, by name as the Transcript gives it.
_Avoid_: voice, participant (except in the output header), author

**Turn**:
A maximal run of consecutive Cues by the same Speaker — one person talking until someone else does.
_Avoid_: utterance, block, message

**Paragraph**:
A part of a Turn, ended by a long pause or, once it has grown long, by the next sentence end; it carries no Speaker label of its own.
_Avoid_: chunk, section

**Backchannel**:
A Turn consisting only of a brief acknowledgement ("Ja.", "Mhm", "Okay") that does not take the floor.
_Avoid_: filler, interjection

### Duplicate tools (`path-dupes`)

**Command**:
An executable name as the shell resolves it on `PATH` — `node`, `uv`, `claude` — regardless of which package ships it.
_Avoid_: tool, binary, package (a package may ship many Commands)

**Provider**:
One source a Command can come from: a single mise tool (the `node` tool's global npm bin counts as its own Provider), a pacman package, the nix profile, the Central Copy, a Bare install, or an Unmanaged file. When a Seat's own link is the Winner over the Central Copy, that is by design and not a finding.
_Avoid_: backend, source, installer

**Bare**:
Describes a Provider installed by a language package manager outside mise: `pip --user`, `uv tool`, pipx, or a Python that uv downloaded. Unlike Unmanaged files, a Bare install has an owner, and the fix is to declare it in mise and then uninstall it.
_Avoid_: stray, loose, user-installed

**Unmanaged**:
A Provider for a file on `PATH` that no package manager owns, such as `/usr/local/bin/uv` or a script in `~/.local/bin`.
_Avoid_: manual, orphan, untracked

**Duplicate**:
A Command with two or more Providers.
_Avoid_: conflict, collision, clash

**Winner**:
The Provider of a Duplicate that comes first on `PATH`, so it is the one that runs.
_Avoid_: active, primary

**Shadowed**:
Describes a Provider of a Duplicate that is not the Winner.
_Avoid_: hidden, overridden, inactive

**Accepted**:
Describes a Duplicate declared intentional, with a reason. It is still reported, but not as a finding.
_Avoid_: ignored, allowed, whitelisted

**Dependency**:
A pacman Provider that other installed packages require, so it cannot be removed and its Duplicate can only be Accepted.
_Avoid_: system package (too broad), required

### Central scripts

**Seat**:
A login account whose home directory is built from this repo by rcm.
_Avoid_: user (any account, Seat or not), profile (the machine kind)

**Script**:
A file in a `local/bin` tier that people run as a Command — not one that is sourced (`env`), and not a wrapper whose job is to come first on a Seat's `PATH` (`gh`).
_Avoid_: tool (too broad: also mise toolchains and nix packages), binary

**Central Copy**:
The one machine-wide set of Shared Scripts, kept up to date by a single maintainer account and placed last on every non-root account's `PATH`. A Seat's own links come before it on `PATH`, so for a Seat it is only a fallback.
_Avoid_: global install, system bin

**Shared Script**:
A Script on the allowlist, checked to run with nothing but what the system provides (no mise, no Seat config), and therefore served from the Central Copy.
_Avoid_: public script, global script
