# TODO

Canonical, git-tracked backlog for this repository. This is the single source
of truth for agent-actionable work. The process agents follow is defined in
[AGENTS.md › Todo Processing](./AGENTS.md#todo-processing).

It lives at the repo root, not under `docs/`, on purpose: rcm links every file
under a directory it finds here, so a `docs/` holding anything but `*.md`
(which `rcrc` excludes) would surface as `~/.docs`. This file is excluded by
that same `*.md` rule and is never linked.

## Conventions

- Item format: `- [ ] [<prio>] <area>: <description>` where `<prio>` is `P1`
  (next), `P2` (soon), or `P3` (someday). Priority is optional on `Backlog`.
  `<area>` is the tool or plane touched: `nvim`, `rcm`, `mise`, `nix`, `hypr`,
  `tmux`, `zsh`, …
- States are expressed by which section an item lives in: `Backlog`,
  `In progress`, `Done`.
- An item may carry an owner tag `@<name>` (e.g. `@claude`) while in progress.
- Keep one line per item; add detail as an indented sub-bullet if needed.
- Every item names its **observable check**. Config has no test suite, so an
  item is not closable until someone has run the changed config and looked at
  it. The scripts with bats suites (`just test`) also follow the Tests rules in
  AGENTS.md. Say which **profile** (`desktop` / `node`) the check was run on; a change
  under the untagged root is only checked once it has been seen on both, or the
  item says why one is enough.

## In progress

## Backlog

- [ ] [P3] path-dupes: recognise the Central Copy (`/opt/dotfiles-bin`) as
  its own Provider kind instead of Unmanaged. A Seat link that wins over it
  is not reported as a finding (docs/adr/0001).
  - Depends on the Central Copy recipes item.
  - Observable check, on a Seat on a node with a Central Copy: `path-dupes`
    shows the Central Copy as the Shadowed Provider of each Shared Script
    and reports no finding for it, while a planted Unmanaged duplicate is
    still reported.

- [ ] [P3] rcm: allowlist Scripts as Shared Scripts. Add one item per Script
  you have a concrete reason to share, not a sweep. Candidates
  based only on their obvious dependencies (unverified): `vtt2md`,
  `k8s-grouped-resources`, `forward-port`, `discover-network.sh`, `d3-kind`.
  - Depends on the Central Copy recipes item.
  - Observable check, for each Script: run it as an account that is not a
    Seat, on a target node, through `/opt/dotfiles-bin`. It succeeds with only
    what the system provides (no mise, no Seat config).

- [ ] [P3] lane: apply the Tests rules to the next few lane changes and
  report how they went. For a fix or a feature, each new bats test is shown
  failing with the fix reverted. No existing assertion is loosened unless
  the item changes intended behaviour.
  - Observable check: each of those proposals for a fix or feature carries
    the red run (fix reverted) and the green run. Every proposal lists any
    change to an existing test with its reason, and labels any
    characterization test.
  - No mutation tooling. At this size, reverting the fix covers the same
    ground. Propose more only if this item turns up weak tests.

- [ ] [P2] gws: re-authenticate on h0 through a Personal-mode OAuth project
  (README-gws.md "One-time setup — browser side"). The current credential
  (External / `Testing` project `sl0p-507808`, logged in 2025-09-25) has
  expired after 7 days: `gws auth status` shows `token_valid: false`. The
  browser steps need a human (new project, Desktop client, enable the
  Drive/Gmail/Sheets/Calendar APIs); the node-side `gws auth login` over an
  SSH tunnel follows.
  - Observable check, on `node` (h0, `sl0p`), which is the only place gws
    runs unattended: `gws auth status` shows the new project's `client_id`,
    and `gws drive files list --params '{"pageSize":1}'` plus one Gmail call
    (`gws gmail users messages list --params '{"userId":"me","maxResults":1}'`)
    exit 0 **more than 7 days after consent**. Then delete the README's
    Status note.
  - If Personal mode refuses a @gmail.com account or Gmail's restricted
    scopes, record that in the README and fall back to publishing an
    External app (README "Fallback: publish an External app").

- [ ] [P3] omp: its default model is retired. A bare `omp <prompt>` on h0
  gets `410 Gone` for `nvidia/llama-3.1-nemotron-70b-instruct` (end of life
  2026-11-15). Nothing in this repo names that model (`omp/agent/models.yml`
  doesn't): it's omp's own default or saved choice. Pick a live default and
  decide whether this repo should declare it.

- [ ] [P3] s0u: a desktop fragment for context7 without a seat manifest.
  On a workstation no seat.yml exists, so s0u skips `port`-style servers and
  opencode/Claude Code get no context7. Either give `tag-desktop` an overlay
  fragment with a `url` for the local `mcp-context7.service` (127.0.0.1:8080),
  or retire that unit. A `url` outranks a `port` merged under it, and is
  wired even without a seat.yml (sovera1gn-n0des 4eee175 pins this in
  `test_a_url_outranks_a_port_merged_under_it`).

- [ ] [P3] hermes: Worktrunk activity markers for hermes sessions. Worktrunk
  ships no hermes plugin; its "Agent CLIs without a plugin" table maps session
  start/turn end/session end to `wt config state marker set 🤖` / `set 💬` /
  `clear`. Only worth it if hermes sessions run in a worktree; check that first.
- [ ] [P3] mise: clean up what `path-dupes` found on `node` (`sl0p`).
  **Needs a human decision** per line: `/usr/local/bin/uv{,x}` (root-owned,
  2026-06-27) and pacman `uv`; `npm -g @anthropic-ai/claude-code` inside mise
  node shadows the declared `npm:` tool; pacman `npm`, `python-pip`, `cloc`
  (nix wins); pip `--user` leftovers in `~/.local/bin` (`f2py`,
  `numpy-config`, `cffi-gen-src`); stale mise installs (java, opentofu, yq).
  - Bare installs (`path-dupes` footer, 2026-12-05): all `pip --user` under
    mise python 3.13, in `~/.local/lib/python3.13/site-packages`.
    **Broken** (shebang points at the pruned 3.13.16, `olevba` exits 126):
    oletools (15 scripts: `olevba`, `mraptor`, `oleid`, …) → declare
    `pipx:oletools` in `tag-user-sl0p/config/mise/conf.d/user.toml`;
    msoffcrypto-tool and pcodedmp came in as its dependencies — declare
    `pipx:msoffcrypto-tool` too if its CLI is used directly; cffi.
    Libraries, not tools: numpy, pandas, openpyxl, cryptography and their
    dependencies → project venvs or uv scripts. Uninstall all through the
    surviving 3.13.18 (`…/python/3.13.18/bin/python3.13 -m pip uninstall`),
    then `~/.local/lib/python3.13` should be empty.
  - uv's own Pythons in `~/.local/share/uv/python` (3.11, 3.12, 3.14) and
    `~/.local/bin/python3.11` → `uv python uninstall`; consider
    `python-preference = "only-system"` in `uv.toml` so uv uses mise's.
  - Prevent recurrence: `PIP_REQUIRE_VIRTUALENV=true`.
  - `asm` / `agent-skill-manager` is a `sudo npm -g` install into `/usr`
    (pacman's npm, not pacman-owned); `config/asm/skills.d` relies on it →
    `npm:agent-skill-manager` in mise, then `sudo npm uninstall -g --prefix
    /usr agent-skill-manager`. Also `/nix/var/nix/profiles/default/bin` is on
    PATH but missing (PATH lint).

- [ ] [P3] transcripts: `vtt2md` passes Markdown metacharacters in speech
  through verbatim — Teams masks profanity as `*******`, which renders as
  stray bold/rules. **Needs a human decision:** escape (lossy for LLMs
  reading raw text) or leave as is.
- [ ] [P3] atuin: spike on MCP and thread capture for the agents
  - **MCP** (`atuin mcp`, read-only history/output/thread search): setup
    writes `~/.claude.json`, `~/.omp/agent/mcp.json`, but for opencode it
    *creates* `opencode.json` beside the tracked `opencode.jsonc`, so that one
    belongs hand-added to `config/opencode/opencode.jsonc`. pi has no MCP
    (`pi mcp add` fails). Hermes writes `config.yaml` (hermes-owned).
  - **Threads** (`[threads] enabled`, daemon): full transcripts incl. tool
    I/O into the record store, `atuin resume [--in <agent>]`. Needs `[daemon]`
    / `[threads]` in `config/atuin/config.toml` and a daemon user unit.
    **Needs a human decision before it is picked:** transcript capture vs.
    privacy (redaction is pattern-based), and sync stays off or self-hosted.
  - Output capture (`--output-capture`, pty-proxy) feeds `atuin_output`; check
    it against tirith before enabling.
  - **Observable check:** a written recommendation per agent, from trying it
    on `node`; for threads, `atuin threads list` showing a captured session.

- [ ] [P3] hypr: Super+C/V in herdr-app send Ctrl+C/V (interrupt, image paste)
  - Omarchy's `default/hypr/bindings/clipboard.lua` sends Ctrl+Shift+C/V only
    to windows tagged `terminal` (`default/hypr/apps/terminals.lua`), and
    Ctrl+C/V to everything else. `herdr-app` (its Wayland app-id) is not on
    that list, so Super+C sends Ctrl+C (unbound: interrupts the agent) and
    Super+V sends Ctrl+V (`terminal.paste_image`, which on Linux never pastes
    text). No `keys.json` binding can catch Super: Hyprland consumes it.
  - Unfixed on omarchy v4.5.0 and on `master` `36b70f1` (2026-11-12); being
    discussed upstream. Revisit once omarchy decides.
  - Interim: `tag-desktop/config/herdr-app/keys.json` is omarchy's own
    `default/herdr-app/keys.json` at `36b70f1` (added after v4.5.0 by
    `8acbf7716`, #18073), linked by rcm so `omarchy-refresh-herdr-app`
    preserves it. Drop it once the installed omarchy ships the file.
  - Candidate local fix: `o.window("herdr-app", { tag = "+terminal" })` in
    `tag-desktop/config/hypr/bindings.lua`. It also makes the window
    transparent like other terminals.
  - **Observable check (desktop):** `hyprctl clients` lists `terminal` in
    herdr-app's tags; in a herdr-app pane, Super+C copies a selection and
    Super+V pastes text.

- [ ] [P2] herdr-core: h0 as the hub for agents across accounts (`sl0p` → `deas`, …)
  - Machine lists are per core (`machines.json` in that core's state): the
    laptop's `hc machine add deas@h0` gives agents ON h0 nothing. For a hub
    that survives the laptop sleeping, h0's `sl0p` core adds the other
    accounts itself: `hc machine add deas@localhost --name deas --install`
    (likewise `c4n4ry`, `devops`).
  - Per herdr-core's source (`remote.rs`, `from_machine`), a dialed machine
    may only call back to terminals here that started work there: parent →
    helper (`hc run --on deas`, `send`, `read`, `wait`) and the helper's
    reports back work over the parent's line; unsolicited agent-to-agent
    messages across accounts do not, by design. Reverse delegation (`deas` →
    `sl0p`) needs `deas`'s core to add `sl0p@localhost` too.
  - Prerequisites per target account: an SSH key from `sl0p` in its
    `~/.ssh/authorized_keys`, and `systemctl --user enable --now
    herdr-core.service` once hc is there (else its terminals have no mise —
    see the closed PATH item). **Needs a human decision before it is picked:**
    a machine entry is effectively a shell as that user (`hc exec`, `hc file
    write`), so each account's owner grants the key, not an agent.
  - **Observable check (`node`, h0):** from an agent in `sl0p`'s core,
    `hc run --on deas --bg --name probe claude "Reply with hc send
    $HC_TERMINAL_ID: probe-ok"` starts by bare name, the `<hc from=…>` report
    reaches the parent, and `hc exec --on deas 'id -un; command -v claude'`
    prints `deas` and a mise shim. Repeat with the laptop asleep: the helper
    keeps running and still reports.

- [ ] [P2] gh: a seat's `git` pushes as `a1auto1gg`, via its forks
  - **Blocked on `sovera1gn-n0des` identity-vault issue 05** (wire `a1auto1gg`
    end to end): the grant (fork vs collaborator vs deploy key) is decided
    there; the fork option was added to 05 on 2026-11-12. The seat key is
    registered (`ssh -T` with it alone answers `a1auto1gg`), but on
    2026-11-12 it could not read the private `deas/sovera1gn-n0des`: no grant
    yet, and no forks.
  - This repo owns the consumer half (ADR-0043): a `Host github.com` entry in
    the seat's `~/.ssh/config` using its seat key (`IdentitiesOnly yes`) —
    **not before the grant**, or pushes lose the forwarded-agent path with
    nothing in its place; and agent instructions to sync the fork before
    starting and open PRs with `gh pr create --repo deas/<repo>`.
  - **Observable check (`node`, the agent seat):** `ssh -T git@github.com`
    answers `a1auto1gg` without a forwarded agent; a push to `deas/<repo>` is
    refused while a push to the fork succeeds; a PR opened from the fork runs
    its checks without secrets.

- [ ] [P3] nvim: `lazy-lock.json` is gitignored while `checker` auto-updates
  - Every machine drifts to whatever was HEAD at its last update.
  - **2026-10-24: the human decided not to commit the lockfile.** Do not pick
    this up without asking first.
- [ ] [P3] hypr: `hyprctl-gate` cannot eval real Lua remotely. It splits
  `$SSH_ORIGINAL_COMMAND` on whitespace, so `eval`/`repl '<code>'` breaks on
  any code with spaces. Option: a fixed verb that reads the code from stdin
  (or base64) and passes it as one argv. **Needs a human decision**: it
  changes what the gate's header promises, and the key can already run
  anything as the desktop user.
  - Observable check, on `node` → `desktop`:
    `echo 'return hl.get_active_window().class' | hyprctl-remote <verb>` prints the class, and `journalctl -t hyprctl-gate`
    logs the request.
- [ ] [P3] asm: add the `archify` diagram skill (github.com/tt-a1i/archify)
  as a pinned fragment, `tag-user-sl0p/config/asm/skills.d/archify.yml`,
  source `github:tt-a1i/archify#v3.3.5:archify`. Not upstream's
  `npx skills@latest add … --global` install, which bypasses asm. Leave out
  the `archify-pr` companion until the core skill has proved useful.
  - Change its defaults: put `[archify explainer: on-demand]` in the global
    agent rules (its default `offer` mode suggests pages in complex answers
    unasked), set `ARCHIFY_UPDATE_CHECK_DISABLED=1` (each `finalize` fetches
    `archify.si/skill-updates/archify/stable.json`), and add `.archify/` to
    the global gitignore (each request writes a folder in the working dir).
  - `finalize` won't pass without a browser (`ARCHIFY_CHROME`), so list
    only the providers and machines that have Chromium. Check how it overlaps
    `show-me`, `dataviz` and `graphify`.
  - Observable check, on `desktop` and on `node` (`sl0p`): after
    `just provision`, `node <skill>/bin/archify.mjs doctor` passes. Then
    `finalize` turns a small workflow diagram into HTML, exits 0, and makes
    no request to archify.si. `git status` in that project shows no
    `.archify/`. A complex question gets no unasked page offer.

- [ ] [P3] agents: adopt `.scratch/` as the per-feature plan store under
  `TODO.md`, as `sovera1gn-n0des` does in its `docs/agents/issue-tracker.md`.
  `TODO.md` stays the prioritized backlog and the only thing a human closes.
  `.scratch/<feature-slug>/` (`spec.md` + `issues/NN-<slug>.md`) holds the
  breakdown of one claimed item that is too big for a single line.
  - Add `docs/agents/issue-tracker.md`, modelled on the `sovera1gn-n0des`
    one but pointing at the root `TODO.md`, not `docs/TODO.md`. Add a short
    pointer in AGENTS.md › Todo Processing, so its "single source of truth"
    wording does not read as ruling `.scratch/` out.
  - Observable check, on `desktop` and on `node` (`sl0p`): with a sample
    `.scratch/<slug>/spec.md` in place, `lsrc` lists nothing under
    `.scratch` and `just rcm-sync` creates no `~/.scratch`. A mattpocock
    skill asked to "publish to the issue tracker" writes under
    `.scratch/<slug>/`, not to Trello or GitHub.
  - Superseded, for a human to close: Plans now live in `docs/plans/<slug>/`,
    never `.scratch/`. `docs/agents/issue-tracker.md` points at the root
    `TODO.md`, and AGENTS.md › Todo Processing says how an item hands off to
    its Plan (commit "agents: Plans and Tickets in docs/plans/<slug>/").
## Done

- [x] [P2] lane: the Lanes process becomes the `lanes` agent skill
  (`skills/lanes/`), installed through asm from this checkout on every
  profile; `docs/lanes.md` is removed. @claude
  - Observable check: in a fresh home with only the untagged fragment linked
    (desktop: no `skills.yml`), the home framework's skills step installs
    `lanes` for claude, opencode and pi; `lsrc` on desktop and node links
    the fragment and not `skills/`; `just test` passes; after merge, `just
    provision` on a node puts `lanes` in `~/.claude/skills/`.
  - The description now names the situation (a working directory under
    `.agents/worktrees/`, a `.lane` file, a "Lanes" section) and the hand-back.
    Check: 5 fresh `claude -p` sessions in a Lane, prompt silent on Lanes,
    load the skill in at least 4.
  - Done 2026-12-19 on a node (h0): merged, `just provision` installed it for
    claude, opencode and pi (failed=0); 5 of 5 fresh sessions loaded it.
    The desktop path was checked in a scratch home, not on a desktop.

- [x] [P1] mise: drop the `python = "3.15"` pin from the node tag.
  On a fresh home it makes python@3.15 an install dependency of every
  `pipx:` tool without installing it first, so `just provision` fails
  (htt and buco on h3, 2026-12-18). Seats use pacman's python; the
  `uvx_args = "--python 3.14"` pins stay. Also drop the `[python]`
  path-dupes exception whose reason was the pin.
  - Observable check, on `node` (sl0p): after `just rcm-sync`,
    `mise config ls`/`mise ls python` show no node-tag python request,
    `which python3` resolves to `/usr/bin`, `mise install --dry-run` raises
    no python@3.15 dependency error, the `pipx:` tools still run, and
    `path-dupes` reports no new unaccepted python finding.
- [x] [P2] rcm: Central Copy recipes for the Shared Scripts of a machine
  (CONTEXT.md "Central scripts", docs/adr/0001). Recipes:
  `just central-setup <maintainer>` and `just central-teardown` (both with
  sudo), and `just central-sync` (run as the maintainer, no sudo).
  - Setup is idempotent and does only the root steps. It creates
    `/opt/dotfiles` and `/opt/dotfiles-bin` (mode 755) owned by the
    maintainer (default `devops`), and installs a `/etc/profile.d` snippet
    that appends `/opt/dotfiles-bin` to the end of `PATH` and skips uid 0.
    The directory's owner is the record of who the maintainer is.
  - Sync rebuilds `/opt/dotfiles-bin`, with one link per Shared Script. The
    first tier that has a Script wins: host, then the machine's profile (as
    `rcrc` detects it), then root. User tiers are never included. Only
    Scripts on an allowlist kept in this repo are linked. The allowlist
    starts empty.
  - Update = the maintainer runs `git pull --ff-only` on `master` in
    `/opt/dotfiles`, then `just central-sync`. Nothing updates by itself.
  - Observable check, on the first target node (name its profile): run
    setup, then as the maintainer clone and sync, with one placeholder
    allowlisted Script. A login shell of a non-Seat, non-root account shows
    `/opt/dotfiles-bin` last on `PATH` and runs the Script. `sudo -i` shows
    it absent. A Seat's `type -a` lists its own link first. Run setup a
    second time and see no change. Teardown leaves none of the three paths.
  - Checked 2026-12-18 in a throwaway Arch incus container (node profile),
    not on a target node; the human accepted that. bash and zsh login
    shells all passed. The snippet is `zz-dotfiles-central.sh` because
    Arch's `perlbin.sh` appended after it otherwise.

- [x] [P3] rcm: untracked files at the repo root get linked into `$HOME` as
  dotfiles. On `node` (h0) `lsrc` lists `~/.fritzbox.json`,
  `~/.46552_Steffan_BlowerDoor.pdf`, `~/.BC600_report.pdf`,
  `~/.discover-network.sh`, `~/.tailscale-policy.jsonc`, `~/.mise.toml` and
  more, from files left in the checkout. Move them out of the repo (a human
  decides where), and consider an `EXCLUDES` pattern for stray types.
  - Observable check: `lsrc` lists none of them, and `just rcm-clean` has
    removed their dangling links.
  - Decided by the human, 2026-12-13: delete the two PDFs, the call `.vtt`
    and `md/` (pdf-to-markdown output); track `discover-network.sh` as
    `local/bin/discover-network.sh`; keep `fritzbox.json` (a LAN scan: the
    repo is public) and `tailscale-policy.jsonc` out of the repo, in
    `~/dotfiles-local/misc/network/` (untracked; `misc` is in EXCLUDES, so
    not linked); leave the root `mise.toml` as is (it stays linked as
    `~/.mise.toml`); no new EXCLUDES pattern. `.cloudflare/` is untracked but
    never linked (rcm skips root dot-entries); left as is, not opened.
  - Seen on `node` (h0, `sl0p`), 2026-12-13: after `just rcm-sync`, `lsrc`
    lists none of the moved or deleted files, only
    `~/.local/bin/discover-network.sh` and `~/.mise.toml` (kept); `just
    rcm-clean` offered their 9 dangling links, removed (with the emptied
    `~/.md/`), and now offers only the older `~/.bin/lab-kali`,
    `~/.bin/lab-target`, `~/.gemini/settings.json`. `discover-network.sh`
    on PATH prints its usage; nmap, jq, xq present; no scan run.
- [x] [P3] rcm: `just rcm-clean` misses dangling links below depth 3
  - It runs `find "$HOME" -maxdepth 3 -xtype l`, so links under
    `~/.config/nvim/lua/...` survive a removal (hit twice on 2026-12-13: the
    old theme link and the codecompanion scaffolding). Sweep the targets rcm
    manages instead of a fixed depth, still prompting per link.
  - Not an unlimited-depth `find` over `$HOME`: the human reports it takes
    very long on `desktop`. Instead, check where each path git has seen
    deleted (history, plus the working tree) was linked.
  - **Observable check:** after removing a tracked file 5 levels deep and
    running `just rcm-sync`, `just rcm-clean` offers its dangling link.
  - `rcm-clean` now offers only dangling links into the dotfiles dirs: found
    3 levels deep (as before), plus, at any depth, at the `$HOME` path of
    each file git has seen deleted (`git log --no-renames --diff-filter=D`
    and `git diff … HEAD`, `tag-*/` / `host-*/` prefix dropped). Still
    `rm -i`, once per link. Narrowed on purpose: the old `-maxdepth 3 -xtype
    l` also offered links rcm never made (chromium's `SingletonLock`,
    `SingletonSocket`, `SingletonCookie`; herdr's `herdr.sock.agent`), which
    are dangling by design.
  - Seen on `node` (h0, `sl0p`), 2026-12-13, with a throwaway tracked
    `config/zzprobe/a/b/deep.txt` (`~/.config/zzprobe/a/b/deep.txt`, 5
    levels), synced then `git rm`ed and synced again: the old recipe did not
    offer it (red), the new one does, in 0.08s. A dangling
    `~/.config/nvim/lua/plugins/neovim.lua` (from deleted
    `tag-desktop/…/neovim.lua`) is offered; a dangling link at a deleted
    path pointing outside the dotfiles (`/nonexistent/random.lua`) is not;
    answering `y` removed exactly the two chosen links. Probe branch, files
    and links removed afterwards. Also offered, left alone: dangling
    `~/.bin/lab-kali`, `~/.bin/lab-target`, `~/.gemini/settings.json`.
    Untagged recipe.
  - Desktop check run by the human on a `desktop`, 2026-12-13, reported
    passing; details not recorded here.
- [x] [P3] rcm: `config/nvim/.neoconf.json` (and `.gitignore`) are tracked
  but never linked: rcm skips dotfiles nested in a directory. Decide whether
  `.neoconf.json` should reach `~/.config/nvim` (e.g. a `hooks/post-up` link)
  or be dropped from the repo.
  - Observable check, on `node` and `desktop`: either
    `~/.config/nvim/.neoconf.json` links to the repo and `:Neoconf show`
    reflects it, or the file is gone and nothing referenced it.
  - Decided by the human, 2026-12-13: drop `.neoconf.json`. Nothing would
    read it: neoconf.nvim is LazyVim's opt-in `lsp.neoconf` extra, enabled on
    neither profile, and its `neodev` section targets a plugin lazydev
    replaced. `config/nvim/.gitignore` stays: git applies it in the repo,
    where it keeps `config/nvim/lazy-lock.json` untracked; it needs no link.
  - Seen on `node` (h0, `sl0p`), 2026-12-13: `git grep -i neoconf` outside
    TODO.md finds nothing; `lsrc` lists nothing for it with node's or
    desktop's profile; `~/.config/nvim` has no such file; `just nvim-check`
    ok; `git check-ignore` still matches `config/nvim/lazy-lock.json` via
    `config/nvim/.gitignore:9`. The file was never linked, so nothing changes
    on either profile.
- [x] [P3] nvim: small cleanups
  - `lazy.lua`: the second `LazyVim/LazyVim` spec repeats `defaults.version = false`.
  - `init.lua`: warns on every start if `osv` is missing; require it inside
    `osv_launch()` instead.
  - codecompanion `log_level = "TRACE"`.
  - `epwalsh/obsidian.nvim` is unmaintained → `obsidian-nvim/obsidian.nvim`.
  - `plugin/after/transparency.lua` lists Telescope/NeoTree/nvim-tree groups
    this config does not use.
  - **Observable check:** headless start clean; obsidian `:checkhealth` clean on a
    machine that has a vault.
  - Done: `init.lua` defines `osv_launch()` always and requires osv inside it
    (no startup warning, osv no longer loaded eagerly); codecompanion's
    `log_level = "TRACE"` dropped (plugin default); obsidian now
    `obsidian-nvim/obsidian.nvim`; transparency.lua's Telescope, NeoTree and
    nvim-tree groups removed (nothing else here names them).
  - Not done, wrong premise: `lazy.lua`'s second `LazyVim/LazyVim` spec is not
    a repeat. LazyVim's own spec pins `version = "*"`, which `defaults.version`
    does not override; that second spec keeps LazyVim on `main` (resolved:
    `branch = "main", version = false`).
  - Seen on `node` (h0, `sl0p`), 2026-12-13: headless start `:messages`
    empty, `just nvim-check` ok; osv not loaded at startup, `osv_launch()`
    runs without error; Normal/NormalNC bg still none. With a scratch `$HOME`
    holding `~/vaults/personal` (node has no vault): the fork loads
    (`726b60c`, 2026-04-12), its client is on workspace `personal`, the
    `:Obsidian…` commands exist, render-markdown's health has no error and
    reports "obsidian: installed but should not conflict". This fork version
    ships no health module, so `:checkhealth obsidian` reports "No
    healthcheck found". The clone and its `lazy-lock.json` entry were removed
    from node afterwards.
  - Desktop check run by the human on a `desktop`, 2026-12-13, reported
    passing; details not recorded here.
- [x] [P3] nvim: let agents in `:terminal` open files in the parent nvim
  - `$NVIM` is set inside `:terminal`; a one-line `nvim-open file:line` wrapper
    around `nvim --server "$NVIM" --remote` plus a sentence in AGENTS.md.
  - **Observable check:** from a `:terminal`, `nvim-open README.md:10` opens it at
    line 10 in the parent instance.
  - `local/bin/nvim-open` (linked to `~/.local/bin`): `drop +LINE` of the
    absolute path via `nvim --server "$NVIM" --remote-expr`, after
    `wincmd p`, so the file opens in the window used before the terminal;
    without `$NVIM` it runs `nvim +LINE FILE`. AGENTS.md › General Guidance
    names it.
  - Seen on `node` (h0, `sl0p`), 2026-12-13, nvim in tmux, `justfile` above a
    `:terminal`: `nvim-open README.md:10` in the terminal exits 0; window 1
    now shows README.md at line 10 (cursor on its line 10), the terminal
    stays in window 2. Against a headless server: `it's dir/a b.txt:2`
    opens at 2, a file named `x:5` opens as itself, no `:LINE` opens at 1, no
    argument prints usage and exits 2. Without `$NVIM` in a plain shell it
    starts nvim on README.md at 10:1. Untagged; `local/bin` has no profile
    input, so `node` is enough.
- [x] [P3] nvim: Mason installs tools outside the mise/nix planes
  - ~37 binaries under `~/.local/share/nvim/mason/bin` on this node, several
    left over from desktop extras (`dlv`, `netcoredbg`, `ktlint`). Where a tool
    is declared in mise or nix, set `mason = false` like `qml.lua` does.
    fff.nvim's `build` downloads a binary for the same reason.
  - **Observable check:** for each moved tool, `:LspInfo` / `:checkhealth`
    shows it resolved from the mise/nix path, not `mason/bin`.
  - Nothing to move. Seen on `node` (h0, `sl0p`), 2026-12-13: none of the 38
    tools in `~/.local/share/nvim/mason/bin` is declared in a tracked mise or
    nix file (`config/mise/conf.d/s0u.toml`, `tag-node/.../h0.toml`,
    `tag-user-sl0p/.../user.toml`, `00-base.nix`, `50-node.nix`). pacman also
    installs `shellcheck`, `shfmt`, `tflint`; left with Mason.
  - Closed by the human's decision, 2026-12-13: Mason keeps managing editor
    tools; one moves only once someone declares it in mise or nix.
- [x] [P3] nvim: codecompanion rules load `CONVENTIONS.md`, not `AGENTS.md` / `CLAUDE.md`
  - The repos here carry `AGENTS.md`; in-editor chat should get the same
    instructions as the CLI agents.
  - **Observable check:** a new codecompanion chat in this repo shows
    `AGENTS.md` among its loaded rules.
  - Needs no config change: `ai.lua` autoloads `{ "conventions", "default" }`,
    and codecompanion's built-in `default` group (config.lua, aa3b23e0)
    already lists `AGENTS.md`, `AGENT.md`, `CLAUDE.md`, `CLAUDE.local.md`,
    `~/.claude/CLAUDE.md`, `.github/copilot-instructions.md` and others. The
    `conventions` group stays: `CONVENTIONS.md` exists in `~/projects/autoweb`
    and `~/projects/contentreich-incubator/cljw0mb`.
  - Seen on `node` (h0, `sl0p`), 2026-12-13: `:CodeCompanionChat` in nvim in
    tmux, cwd this repo, lists rules `.github/copilot-instructions.md`,
    `AGENTS.md`, `CLAUDE.md`, `~/.claude/CLAUDE.md`. No prompt sent.
    Untagged and unchanged, so `node` is enough.
- [x] [P3] nvim: settle on one agent stack
  - Present today: copilot, sidekick, codecompanion (ACP → `opencode-sandbox`),
    VectorCode (disabled, but its `build` still runs `uv tool install`), mcphub
    remnants. Proposal: sidekick for terminal CLIs, codecompanion only if
    in-buffer chat is wanted.
  - Decided by the human, 2026-12-13: keep sidekick (terminal CLIs) and
    codecompanion (in-buffer chat); drop VectorCode.
  - **Observable check:** `:Lazy` lists only the chosen plugins; the chosen
    entrypoints open `claude` / `opencode` on both profiles.
  - Removed the (disabled) VectorCode spec from `ai.lua`; nothing else to
    drop: mcphub remnants went with the `random.lua` split, copilot stays as
    sidekick's NES LSP (and the `ai.copilot` extra on `desktop`). VectorCode
    was not installed on `node` (no plugin dir, no uv tool).
  - Seen on `node` (h0, `sl0p`), 2026-12-13: resolved lazy.nvim specs before
    vs after differ only by VectorCode leaving the disabled list; AI plugins
    are codecompanion (+history) and sidekick. In nvim in tmux:
    `require("sidekick.cli").toggle({ name = "claude" })` opens claude (its
    folder-trust prompt), `name = "opencode"` opens opencode (a child
    `opencode.exe`, UI up within 10s), `:CodeCompanionChat` opens a chat
    buffer. No prompt sent. `just nvim-check` ok.
  - Desktop check run by the human on a `desktop`, 2026-12-13, reported
    passing; details not recorded here.
- [x] [P3] nvim: `lua/plugins/random.lua` is a 500-line grab bag
  - Split by concern (`ai.lua`, `finder.lua`, `notes.lua`, `lang-extra.lua`) and
    delete the commented-out blocks (mcphub, old sidekick, old obsidian,
    lualine workaround) — git keeps them.
  - **Observable check:** `:Lazy` shows the same plugin set before and after
    (diff the list), headless start clean.
  - Split into `ai.lua` (codecompanion, VectorCode), `finder.lua` (fff, oil),
    `git.lua` (vscode-diff, difft), `notes.lua` (obsidian + vault discovery,
    render-markdown, neovim-tips), `lang-extra.lua` (Fennel, Clojure,
    neotest-python, mini.test) and `editor.lua` (hardtime, smear-cursor).
    Deleted the commented-out mcphub, old sidekick, old obsidian, lualine
    workaround, local-lua dap adapter, `inspect_to_buffer`, and dead
    codecompanion option blocks.
  - Seen on `node` (h0, `sl0p`), 2026-12-13: a headless dump of every
    resolved lazy.nvim plugin spec (merged opts, keys, events, deps, …),
    before vs after, with node's extras (71 plugins) and with desktop's
    `config/nvim/lazyvim.json` (101 plugins): same plugin set, all specs
    identical except nvim-treesitter `ensure_installed` listing `fennel`
    before `qmljs` (merge order: `lang-extra.lua` now sorts before
    `qml.lua`); same entries. Headless `:messages` empty; `just nvim-check` ok.
- [x] [P3] nvim: dead scaffolding copied from codecompanion's repo
  - `tests/`, `scripts/minimal_init.lua`,
    `lua/plugins/example.lua`, `lua/sandbox.lua`. `tests/test_cmds.lua`
    requires a `tests.helpers` that does not exist. All are linked into
    `~/.config/nvim`. Run `just rcm-clean` after removal for the stale links.
  - **Observable check:** `lsrc | grep nvim` no longer lists them; headless start
    has empty `:messages`.
  - Removed `tests/`, `scripts/minimal_init.lua`, `lua/plugins/example.lua`.
    `lua/sandbox.lua` kept, by the human's choice: it is a `vlt.clj` vault
    helper, not codecompanion scaffolding. (`config/nvim/Makefile` went with
    the `just nvim-check` item.)
  - Seen on `node` (h0, `sl0p`), 2026-12-13: no file references them;
    `lsrc` lists none of them (only `sandbox.lua`); the 4 dangling links
    under `~/.config/nvim` (deeper than `just rcm-clean`'s `-maxdepth 3`)
    and the emptied `tests/`, `scripts/` removed by hand; headless start
    `:messages` empty; `just nvim-check` ok. Untagged; removals only, so
    `node` is enough.
- [x] [P3] nvim: `autocmds.lua` passes an undefined global as the augroup
  - `group = nativeTermGroup` is `nil`, so the TermOpen autocmd has no group and
    re-registers on every re-source. Use `nvim_create_augroup(…, { clear = true })`.
  - **Observable check:** `:source` the file twice, `:autocmd TermOpen` lists the
    callback once, under the named group.
  - Seen on `node` (h0, `sl0p`), 2026-12-13: sourcing the file twice in
    `nvim --clean` gave 2 `TermOpen term://*` autocmds, both `group=nil`,
    before the fix; after it, 1, under `user_native_term`. In the full config
    a `:terminal` gets its buffer-local `<C-h>`, `<C-k>`, `<Esc><Esc>` maps;
    `just nvim-check` ok. Untagged, but the file has no profile-specific
    input, so `node` is enough.
- [x] [P2] nvim: confirm sidekick's Copilot status error in a real session
  - 2026-10-24, after enabling the sidekick extra on `node` (`8c19b51`), a
    headless `:checkhealth sidekick` reported `Sidekick is not handling Copilot
    LSP status notifications for client: 1`. Suspected artifact of force-loading
    sidekick after the LSP had attached; not verified.
  - **Observable check:** interactive nvim on `node`, open a file, run
    `:checkhealth sidekick` — no `ERROR`. If it persists, find the cause.
  - Seen on `node` (h0, `sl0p`), 2026-12-13, interactive nvim in tmux,
    `justfile` open: `:checkhealth sidekick` has no ERROR. "Copilot LSP
    `copilot` is enabled" and "Sidekick is handling Copilot LSP status
    notifications for client: 1"; client 1 is `copilot`. 9 WARNINGs, all
    AI CLI tools not installed. So the old error was a headless artifact, as
    suspected. `just nvim-check` (headless) still lists `sidekick: ERROR No
    Copilot LSP server is enabled`: the same artifact, as headless never
    enables the copilot server. No config change.
- [x] [P2] nvim: no one-keystroke review of what an agent changed
  - `vscode-diff.nvim` (`:CodeDiff`), `difft.nvim` and mini-diff are installed
    with no keymaps. Bind e.g. `<leader>gR` (working tree vs HEAD) and
    `<leader>go` (mini-diff overlay toggle).
  - **Observable check:** after an uncommitted edit, `<leader>gR` opens a diff of
    exactly the changed files; which-key lists both maps.
  - `<leader>gR` → `:CodeDiff` added to the vscode-diff spec in
    `random.lua`. `<leader>go` already exists on `desktop` (LazyVim's
    mini-diff extra, in `config/nvim/lazyvim.json`); `node` uses
    `tag-node/config/nvim/lazyvim.json`, which lacked that extra; the human
    chose to enable it there too (mini.diff replaces gitsigns on `node`).
  - Seen on `node` (h0, `sl0p`), 2026-12-13, nvim in tmux on a scratch repo
    (3 committed files, uncommitted edits to 2): `<leader>gR` opened the
    CodeDiff explorer listing `Changes (2)` alpha.txt and gamma.txt only,
    alpha's added line shown in the diff; `:WhichKey <leader>g` lists
    `R ➜ Review Changes (CodeDiff)`; `just nvim-check` ok. First use
    downloaded `libvscode_diff_4.2.2.so` into the plugin dir.
  - Seen on `node`, same day, after adding the mini-diff extra: in a modified
    file `<leader>go` turns mini.diff's overlay on then off again
    (`MiniDiff.get_buf_data(0).overlay` false → true → false, 1 hunk),
    the changed word is highlighted; gitsigns is not loaded;
    `:WhichKey <leader>g` lists `o ➜ Toggle mini.diff overlay` and `R`;
    `just nvim-check` ok.
  - Desktop check run by the human on a `desktop`, 2026-12-13, reported
    passing; details not recorded here.
- [x] [P2] nvim: buffers go stale while an agent edits files from another pane
  - LazyVim only `checktime`s on `FocusGained`/`TermClose`/`TermLeave`;
    `FocusGained` does not reach nvim inside tmux without `focus-events on`,
    which no tmux config here sets.
  - Fix with `set -g focus-events on` plus a `checktime` on `CursorHold` /
    `BufEnter`, or sidekick's `cli.watch` — decide which, not both.
  - **Observable check:** with a file open in nvim, edit it from another tmux
    pane (e.g. `claude` or `sed -i`); the buffer shows the change without `:e`,
    on `node` and `desktop`.
  - Needs no config change. Neovim 0.13 `'autoread'` (default on) uses file
    system watchers and reloads buffers on external change (`news.txt`:
    "'autoread' uses file system watchers to detect external changes in
    real-time"). The premise above is also stale: `config/tmux/tmux.conf`
    sets `focus-events on`. sidekick's `cli.watch` would not cover this: it
    runs only while a sidekick terminal is open inside nvim.
  - Seen on `node` (h0, `sl0p`), 2026-12-13, neovim 0.13.0-1 (pacman), in a
    throwaway tmux server on this repo's tmux.conf with a focused client
    attached: nvim pane inactive throughout, the file changed from the other
    pane by `echo >`, `sed -i` (twice) and write-then-`mv` (twice); each time
    `capture-pane` showed the new line within 3s, no `:e`, no pane switch.
    Not yet seen on `desktop`, which needs nvim >= 0.13 for this.
  - Approved by the human after review, 2026-12-13; a `desktop` result is
    not recorded here.
- [x] [P3] agents: point AGENTS.md step 4's nvim example at `just nvim-check`
  - "Validate" still describes the nvim check in prose ("a start with empty
    `:messages` and `:checkhealth` for the touched plugin"). Name
    `just nvim-check` there, and say its `:checkhealth` ERRORs only inform.
  - **Observable check:** the AGENTS.md diff names `just nvim-check` in step 4;
    `just nvim-check` still exits 0. Profile: n/a (docs only; `*.md` is
    rcm-excluded).
  - Seen on `node` (h0, `sl0p`), 2026-12-13: the AGENTS.md diff names
    `just nvim-check` in step 4; `just nvim-check` exits 0.
- [x] [P2] nvim: no mechanical check an agent can run after touching `config/nvim`
  - Replace the dead codecompanion `Makefile` with a `just nvim-check`: headless
    start that fails on any error in `:messages`, plus a filtered
    `:checkhealth` dump. (Note: mason-lspconfig skips `ensure_installed` when
    headless, so missing servers only show up interactively.)
  - **Observable check:** `just nvim-check` exits 0 on a clean tree, and exits
    non-zero after deliberately introducing a `require("nope")` in a plugin spec.
  - Done as `just nvim-check` (depends on `rcm-sync`) running
    `misc/nvim-check.lua` (rcm-excluded) via `--cmd`. It fires `VeryLazy`,
    which headless never gets, and reads errors from lazy's spec notifs and
    snacks' notifier history as well as `:messages`: LazyVim replays early
    notifications through snacks, past any `vim.notify` wrapper.
  - Seen on `node` (h0, `sl0p`), 2026-12-13: clean tree exits 0 in ~10s,
    listing 8 `:checkhealth` ERRORs that are headless artifacts or the
    sidekick item; `require("nope")` in `lua/plugins/zz-nope.lua` exits 1
    (`Failed to load plugins.zz-nope`); a `VeryLazy` plugin whose `config`
    errors exits 1 (`Failed to run config for zz-boom`).
  - Desktop check run by the human on a `desktop`, 2026-12-13, reported
    passing; details not recorded here.
- [x] [P2] nvim: the desktop theme plugin is a tracked symlink into `/home/deas`
  - `tag-desktop/config/nvim/lua/plugins/neovim.lua` →
    `/home/deas/.local/state/omarchy/current/theme/neovim.lua`. Any other login
    carrying the `desktop` tag gets a link it cannot read (observed
    2026-10-24 as `sl0p`: `Permission denied`).
  - Either move it to `tag-user-deas-desktop/` or have provisioning create it
    relative to `$HOME` instead of tracking an absolute target.
  - The hot-reload plugin `require`s `plugins.theme`, so the file must be
    `theme.lua`; the rename to `neovim.lua` in `58347e8` broke hot-reload.
  - **Observable check:** `readlink ~/.config/nvim/lua/plugins/theme.lua`
    resolves under the current user's `$HOME` on a desktop, nvim starts with
    the omarchy theme's colorscheme, and switching the omarchy theme still
    hot-reloads nvim.
  - Done as `tag-desktop/config/nvim/lua/plugins/theme.lua`, which `dofile`s
    the theme from `$HOME`, plus an `fs_poll` on that theme file in
    `omarchy-theme-hotreload.lua`: lazy's change detection only stats
    `lua/plugins`, which no longer changes on a theme switch.
  - Seen on `node` (h0, `sl0p`), 2026-12-13, headless nvim with a scratch
    `$HOME` holding a fake omarchy state dir: starts with the theme's
    colorscheme; flipping `current` to another theme switches it within 3s
    with no manual event; no theme file starts on LazyVim's default; `:messages`
    empty.
  - Desktop check run by the human on a `desktop`, 2026-12-13, reported
    passing; details not recorded here.
- [x] [P2] agents: adopt the "Tests" rules for the scripts with bats
  suites (`local/bin/lane`, `lane-claude-hook` and `tests/*.bats`) as a
  delta in AGENTS.md › Todo Processing. Why: agent-written tests tend to
  assert what the code does, and a weakened test hides from a pass count.
  This repo's loop states its rules itself. Config is out of scope,
  because step 4's observable check already covers it.
  - Observable check: the AGENTS.md diff adds a "Tests" block under Rules,
    scoped to scripts that have a bats suite. TODO.md's "there is no test
    suite here" line is corrected. `just test` stays green with no test
    file touched. Profile: n/a (docs only; `*.md` is rcm-excluded).
  - Seen 2026-12-13 (commit `20dff79`): the AGENTS.md diff adds the Tests block
    (+17), TODO.md drops "there is no test suite here", `just test` runs
    68 ok and 0 not ok, and no file under `tests/` or `local/bin/` changed.
    No profile check: both files are `*.md` (rcm-excluded).

- [x] [P3] nvim: turn on `systemd-lsp` for unit files. nvim-lspconfig
  already ships a `systemd_lsp` config (JFryy/systemd-lsp) and Mason has
  `systemd-lsp`; nothing enables it. Add `config/nvim/lua/plugins/systemd.lua`
  (untagged root: most units live in `tag-node`) in the style of `qml.lua`.
  - Observable check, on both `desktop` and `node`: open
    `tag-node/config/systemd/user/hermes-backup.timer`; `:checkhealth vim.lsp`
    shows `systemd_lsp` attached, `K` on `OnCalendar` shows its docs, a typo'd
    key (`OnCalender=`) gets a diagnostic, and `:messages` is empty. Also
    note whether Quadlet keys (`Image=` in a `.container`) are understood or
    flagged as unknown.
  - Seen on `node` (h0, `sl0p`), 2026-12-12: in a tmux-hosted nvim, Mason
    installed `systemd-lsp` (registry v2026.12.03) on first open and it
    attached; `:checkhealth vim.lsp` lists `systemd_lsp` on
    `hermes-backup.timer`; `K` on `OnCalendar` shows the systemd.timer(5)
    text; `OnCalender=daily` gets "Unknown directive 'OnCalender' in [Timer]
    section"; `:messages` empty. Quadlet: a `.container` under
    `containers/systemd/` gets no diagnostics for `Image=`, `PublishPort=`,
    `Volume=`, and hover on `Image=` documents it. Headless nvim does not
    auto-install (mason-lspconfig skips `ensure_installed` when headless).
    `desktop` not yet seen.
  - Closed by the human on 2026-12-12; not seen: `desktop`.

- [x] [P3] nvim: lint systemd units on save with nvim-lint, running
  `systemd-analyze verify` (or Mason's `systemdlint`; pick one, say why).
  Units verified from the repo path may fail on `ExecStart=` binaries absent
  on this profile; decide whether that is noise to filter.
  - Observable check, on both profiles: saving a unit with a bad
    `OnCalendar=` value shows a diagnostic; a clean unit (`hermes-backup.timer`)
    shows none; `:messages` empty.
  - Picked `systemd-analyze verify` (nvim-lint's `systemd-analyze`): it ships
    with systemd on both profiles and is systemd's own parser, so it knows
    every key and value this systemd (262) knows; `systemdlint` is an extra
    PyPI package with its own directive list, and was not tried. The
    `ExecStart=` noise needs no filter: "Command … is not executable" has no
    line number, and nvim-lint's `%f:%l:%m` keeps only `file:line:` messages
    for the linted buffer. A `condition` skips Quadlet and drop-in files,
    which verify refuses ("Failed to prepare filename").
  - Seen on `node` (h0, `sl0p`), headless nvim, 2026-12-12: the repo's
    `hermes-backup.timer` and `herdr-core.service` show no diagnostics; a copy
    of the timer saved with `OnCalendar=dayly` shows `[systemd] L5: Failed to
    parse calendar specification, ignoring: dayly`; a `.service` with
    `Restartt=` and a missing binary shows the unknown key only — once from
    `systemd`, once from `systemdls` (the LSP; both kept); a Quadlet
    `.container` shows none; `:messages` empty each time. `desktop` not yet
    seen.
  - Closed by the human on 2026-12-12; not seen: `desktop`.

- [x] [P3] nvim: run `systemctl --user daemon-reload` after saving a unit.
  A `BufWritePost` autocmd for files whose path contains `systemd/user/`
  (repo and `~/.config` paths alike), so edits made in the repo take effect
  without a manual reload. Prefer this over `systemctl --user edit --full`,
  which replaces the rcm symlink with a regular file (confirmed below).
  - Observable check, on `desktop`: change `Description=` of an installed
    user unit in the repo, save, and `systemctl --user show -p Description
    <unit>` reports the new text without a manual reload; `systemctl --user
    status <unit>` no longer warns "changed on disk". Revert afterwards.
  - Done in `config/nvim/lua/plugins/systemd.lua`: a `BufWritePost` autocmd
    on `*/systemd/user/*` and `*/containers/systemd/*` (Quadlet's generator
    runs on reload) runs `systemctl --user daemon-reload` asynchronously and
    warns only if it fails.
  - Seen on `node` (h0, `sl0p`), 2026-12-12, which has a running user
    manager and rcm-linked units, so the check ran there instead of on
    `desktop`. A throwaway `claude-reload-test.service` (oneshot,
    `RemainAfterExit=yes`, started), its source under a `systemd/user/` path
    and symlinked into `~/.config/systemd/user` as rcm does; headless nvim
    edits `Description=` and saves. Autocmd off (control): manager keeps the
    old text, `NeedDaemonReload=yes`, `status` warns "changed on disk".
    Autocmd on: new text at once, `NeedDaemonReload=no`, no warning. A
    drop-in `claude-reload-test.service.d/override.conf` saved the same way
    took effect at once. `:messages` empty each time. The unit, drop-in and
    link were removed afterwards. An unloaded unit is no test: `systemctl
    show` reads it fresh from disk either way.
  - `systemctl --user edit --full` on that symlinked unit (under a pty,
    scripted editor): "Successfully installed edited file", the link became
    a regular 0644 file, and the source file kept the old text.
  - Not seen: a Quadlet file (no `~/.config/containers/systemd` on `node`);
    `desktop`.
  - Closed by the human on 2026-12-12; not seen: `desktop`; a Quadlet file.

- [x] [P3] nvim: snippets for systemd units: a basic `.service` and a
  `.timer` + oneshot `.service` pair, modelled on `hermes-backup.{timer,service}`.
  Use the snippet engine LazyVim already runs (check which before adding one).
  - Observable check, on either profile: in a new `x.service` under a
    `systemd/` path, the snippet trigger appears in completion and expands to
    a unit that `systemd-analyze verify --user` accepts.
  - LazyVim here completes with blink.cmp, whose snippets source reads
    `config/nvim/snippets/package.json` (it already held clojure.json);
    friendly-snippets has no systemd set. Added `systemd.json` there:
    `service` (long-running, `WantedBy=default.target`), `oneshot` (for a
    timer, no `[Install]`, as `hermes-backup.service`) and `timer` (as
    `hermes-backup.timer`). `ExecStart=` defaults to `/usr/bin/true`, a
    placeholder that verifies.
  - Seen on `node` (h0, `sl0p`), 2026-12-12, nvim in tmux, new files under a
    scratch `systemd/user/`: typed key by key, `onesh` and `timer` open the
    menu with the snippet (`~`) first and a preview; `service` (sent in one
    burst, so `<C-Space>` opened the menu) the same. Each accepted with
    Enter and saved; `systemd-analyze --user verify x.service job.service
    job.timer` exits 0 with no output. `:messages` only the write notices.
    Caveat: on `time` alone friendly-snippets' global `time` (inserts the
    clock) ranks first; on `timer` this one does.
  - Closed by the human on 2026-12-12; not seen: `desktop`.

- [x] [P2] agents: select context7 for agy, omp and hermes in the s0u overlay
  - s0u (sovera1gn-n0des 091d0ab, unpushed) wires them from the same top-level
    `mcp_servers`: `agy: {mcp: [...]}` → `~/.gemini/config/mcp_config.json`,
    `omp: {mcp: [...]}` → `~/.omp/agent/mcp.json`, `hermes: {mcp: [...],
    mcp_profiles: [...]}` via `hermes config set` (default profile list
    `[default]`; sl0p also has `htt`). Each takes `mcp_absent:` as a tombstone.
    `00-base.yml` already has a `hermes:` key (managed_env), so merge into it.
    tavily is skipped for all three (they can't read a key from a file); agy
    skips `type: sse`. Never rcm-ship those two JSON paths: this repo has
    `omp/agent/models.yml` only, and neither file exists in sl0p's home today.
  - Selected in `00-base.yml` (`agy`, `omp`, `hermes.mcp`); sl0p's
    `50-sl0p.yml` sets `hermes.mcp_profiles: [default, htt]`, since `htt` is
    sl0p's own profile. The s0u side was pushed (sovera1gn-n0des 091d0ab).
  - Seen on `node` (h0), after provision at s0u 091d0ab: both JSON files are
    real 0600 files with context7 at `http://172.17.42.1:8932/mcp`, and
    `agy mcp list` shows context7 `enabled` at that URL. omp has no `mcp list`
    (it reads the words as a prompt), so omp is unchecked beyond its file.
    hermes, after a second provision at s0u 7439657 (changed=0):
    `hermes config get mcp_servers` and `hermes -p htt config get mcp_servers`
    both show context7 at that URL, enabled; htt's `webfront`
    (127.0.0.1:8090) is untouched. Every part of this item's check has been
    seen on `node` except a live omp connection; ready for a human to close.
  - Observable check: after `just provision`, both JSON files exist with
    context7 at the manifest's `mcp_host:8932`; `hermes config` shows context7
    unchanged in `default` and `htt` (the hand-typed entries already match),
    and htt's `webfront` untouched. On `node` (h0); `desktop` has no hermes.
  - Closed by the human on 2026-12-12 in a triage of stale items; not seen:
    omp's live context7 connection.

- [x] [P2] opencode: context7 MCP from the seat manifest, not a dead
  `localhost:8080`
  - The three `config/opencode/*.jsonc` hardcoded context7 at the old desktop
    unit's `localhost:8080`; on `node` (h0) nothing listens there, while the
    shared server is on `mcp_host:8932`. s0u (sovera1gn-n0des 149fedf, ADR-0055
    amendment) now writes opencode's servers into `~/.config/opencode/opencode.json`
    from a top-level `mcp_servers` + `opencode.mcp`, so the overlay declares
    the servers once and the `.jsonc` files drop context7 (they load later and
    would win). `opencode-sandbox.jsonc` is out of scope (container).
  - The s0u change was pushed (sovera1gn-n0des dev, 091d0ab); the check waits
    on devops refreshing the node mirror and a `just provision`.
  - Observable check: after `just provision`, `~/.config/opencode/opencode.json`
    has `mcp.context7` at `http://172.17.42.1:8932/mcp`; `opencode debug config
    --standalone` shows it alongside huggingface and the rest, also under
    `OPENCODE_CONFIG=…/opencode-cn.jsonc` and `-omoc`; `opencode mcp list`
    shows context7 connected; `~/.claude.json` still has context7 at the same
    URL. Seen on `node` (h0), after provision at s0u 091d0ab / dotfiles
    29a72f1: `opencode.json` is a real 0600 file with `mcp.servers.context7`
    at that URL; `opencode debug config --standalone` loads it and then
    `opencode.jsonc` (huggingface and the rest intact); no `.jsonc` names
    context7; `~/.claude.json` unchanged; the endpoint answers `initialize`
    with 200. NOT seen: context7 connected. opencode 2.4.6's `mcp list
    --standalone` prints "No MCP servers configured" here even for the
    pre-change `opencode.jsonc` in a scratch XDG_CONFIG_HOME, so that check
    can't be run this way; a real opencode session calling a context7 tool
    is still needed. `desktop` not seen: without a seat.yml
    the `port`-style context7 is skipped there, so opencode on a workstation
    loses context7 until a desktop fragment gives it a `url` (Backlog).
  - Closed by the human on 2026-12-12 in a triage of stale items; not seen:
    context7 connecting in a live opencode session; `desktop`.

- [x] [P3] nushell: Worktrunk's shell integration, so `wt switch` cds a nu
  shell too
  - `just wt-nu` runs `wt config shell install nu`, which writes the
    generated wrapper to `~/.local/share/nushell/vendor/autoload/wt.nu`; nu
    loads that directory itself, so `config/nushell/` is untouched. No copy
    checked in, as `config/nushell/zoxide.nu` is: an older wrapper warns
    "shell wrapper is out of date" after a `wt` upgrade, so `provision` and
    `upgrade` both run `wt-nu`. Skipped where `wt` or `nu` is missing.
  - Observable check: after `just wt-nu`, a new `nu` has `wt` as a custom
    command, `wt switch <branch>` moves `$env.PWD` into that worktree and
    back, `wt config show` says "Shell integration active", and `wt <TAB>`
    completes subcommands. On `node` (h0, nu 0.117.0, wt 0.81.0): all seen
    but `<TAB>` itself, for which the completer `nu-complete wt` was called
    and returned `switch` for `wt sw`; a second `just wt-nu` says "Already
    configured". `desktop` not seen.
  - Closed by the human on 2026-12-12 in a triage of stale items; not seen:
    `desktop`.

- [x] [P2] shell: Worktrunk's shell integration, so `wt switch` cds the
  shell
  - `wt config shell init` evaluated in `tag-node/config/s0n/rc.d/60-deas.sh`
    (bash) and `tag-desktop/zshrc` (zsh), probed with `command -v wt`; not
    `wt config shell install`, which appends to the seeded `~/.bashrc`.
    Nushell has its own item.
  - Observable check: in a new interactive shell, `type -t wt` says
    `function`; `wt switch <branch>` moves `$PWD` into that worktree and
    back; `$WORKTRUNK_DIRECTIVE_CD_FILE` is empty afterwards; `wt config show`
    says "Shell integration active"; `wt <TAB>` completes. On `node` (h0,
    bash 5.3, wt 0.81.0) all were seen. On `desktop` only a `zsh -f` load
    of the init was seen (`wt` a function, completion bound); the full
    zshrc on a workstation is still to check.
  - Closed by the human on 2026-12-12 in a triage of stale items; not seen:
    the full zshrc on `desktop`.

- [x] [P2] agents: every seat gets Worktrunk's agent plugins
  (worktrunk.dev/claude-code): Claude Code's `worktrunk@worktrunk`, declared
  in `config/s0u/overlay.d/00-base.yml`, and for codex, opencode, pi, omp and
  agy wherever installed, `just wt-agents` (run by `provision`; `upgrade`
  refetches agy's)
  - Observable check: after `just provision`, `~/.claude/settings.json`
    enables `worktrunk@worktrunk` and lists the `worktrunk` marketplace, and
    `claude plugin list` shows it enabled; `just wt-agents` writes
    `~/.config/opencode/plugins/worktrunk.ts`, `~/.pi/agent/extensions/` and
    `~/.omp/agent/hooks/pre/` copies, `agy plugin list` shows `worktrunk`, and
    a second run changes nothing; an agent session in a git repo sets 🤖 in
    `wt list` and clears it on exit. Run on this account's profile only; the
    other seats get it at their next provision.
  - Closed by the human on 2026-12-12 in a triage of stale items; not seen:
    `claude plugin list`, a no-op second `just wt-agents`, the 🤖 marker in `wt
    list` (the plugin files, settings and `agy plugin list` were seen on
    `node` that day).

- [x] [P2] bash: full `mise activate bash` in tag-node's 60-deas.sh, so
  interactive non-login shells load per-directory mise `[env]`
  - From the sovera1gn-n0des session (2026-11-12): herdr-core.service starts
    the core with `bash -lc` (login, non-interactive), so profile.d gives
    shims only. Its terminals are interactive non-login shells that read just
    ~/.bashrc, so no cd hook ever loads, and in owners/s0n
    ANSIBLE_VAULT_PASSWORD_FILE stays unset (`ansible-vault edit` prompts).
  - **Observable check (`node`, `devops` on h0):** in a fresh herdr pane,
    `cd owners/s0n` sets `ANSIBLE_VAULT_PASSWORD_FILE`; `type -a hc` still
    lists `~/.local/bin/hc` first; an ssh login shell keeps exactly one mise
    hook.
  - Closed by the human on 2026-12-12 in a triage of stale items; not seen:
    the `devops` check on `node`.

- [x] [P3] mise: `path-dupes trace <cmd>` explains one Command — every copy
  on PATH in order, its Provider, the Winner, and the suggested fix — even when
  the Command is not a Duplicate (idea from pathlint's `trace`)
  - **Observable check:** `path-dupes trace uv` lists mise / Unmanaged /
    pacman in PATH order; `trace` on a single-Provider Command shows it alone;
    an unknown Command exits non-zero.
  - Observed on `node` (`sl0p`) 2026-12-05: `trace uv` lists 4 PATH entries
    — mise (install), mise shim (same Provider as #1), Unmanaged
    `/usr/local/bin/uv`, pacman `uv` — with both fixes; `trace restic` shows
    one Provider (install + shim), "not a Duplicate"; `trace olevba` the
    broken pip install and its fixes; `trace java` the inactive shim falling
    through to pacman; `trace gh` Accepted; `trace nosuchcmd` exits 1;
    `trace node --json` parses. Symlinks show their target.
  - Closed by the human on 2026-12-12 in a triage of stale items; not seen:
    `desktop`.

- [x] [P3] mise: `path-dupes --accept <cmd>` prints a ready-to-paste
  Accepted table for a Duplicate, `winner` filled from what wins now and
  `reason = "TODO"`; it prints only, never writes a file
  - **Observable check:** `path-dupes --accept node` prints a table that,
    pasted into a temp `--accepted-dir`, turns `node` Accepted; a Command that
    is not a Duplicate exits non-zero with a message.
  - Observed on `node` (`sl0p`) 2026-12-05: `--accept node` prints
    `[node]` / `winner = "mise"` / `reason = "TODO"` under a comment naming
    who wins over whom and "already Accepted in …/node.toml"; written to a
    temp `--accepted-dir`, `--json` shows `node` Accepted from that file
    (likewise `uv`); `--accept restic` (one Provider) and
    `--accept nosuch` exit 1 with a message.
  - Closed by the human on 2026-12-12 in a triage of stale items; not seen:
    `desktop`.

- [x] [P3] mise: `path-dupes` lints PATH itself — missing, duplicate
  (same real dir twice) and writable-by-others directories (idea from
  pathlint's `lint`)
  - **Observable check:** with a PATH holding a missing dir, a dir listed
    twice and a `chmod o+w` temp dir, each is reported once; the real PATH on
    `node` reports what it finds, or nothing.
  - Observed on `node` (`sl0p`) 2026-12-05: a PATH with a missing dir, an
    `o+w` dir, a `1777` dir, `/bin` after `/usr/bin`, an empty and a
    relative entry reports each once (9 findings incl. the real PATH's own),
    listed before the Duplicates; also relative/empty entries, beyond the
    item's three. The real PATH reports one: `#41
    /nix/var/nix/profiles/default/bin` missing (nix's default profile, unused
    here). `--json` has `.path_lint`; exit code unchanged.
  - Closed by the human on 2026-12-12 in a triage of stale items; not seen:
    `desktop`.

- [x] [P3] mise: `path-dupes` Bare installs beyond Python — `cargo install`
  (`~/.cargo/bin`), `go install` (`~/go/bin`), `gem --user`, `npm -g`
  outside mise (`/usr/lib/node_modules` files pacman does not own)
  - **Observable check:** none of these exist on `node` (`sl0p`), so with
    fake installs (via `CARGO_HOME`, `GOBIN`, a gem user dir and an npm
    prefix in the scratchpad, put first on PATH) each shows as its own Bare
    kind with the package name, a mise declaration (`cargo:`, `go:`, `gem:`,
    `npm:`) and an uninstall; pacman-owned files under `/usr/lib/node_modules`
    (e.g. `mermaid-cli`'s) stay pacman; the real report is unchanged.
  - Observed on `node` (`sl0p`) 2026-12-05: fake `ripgrep` (cargo ledger),
    `example.com/hello` (a real `go build` into `GOBIN`, package read with
    `go version -m`), `rubocop` (gem wrapper; flagged broken — no
    `/usr/bin/ruby3.3`) and `@acme/tool` (npm prefix) each show as their own
    Bare kind with `cargo:`/`go:`/`gem:`/`npm:` and an uninstall; the gem
    dir was injected by loading the script with `GEM_USER_DIRS` patched.
    `trace mmdc` stays pacman `mermaid-cli`. The real report is **not**
    unchanged: it gained one true finding, `npm agent-skill-manager`
    (`/usr/bin/asm`, `sudo npm -g` with prefix `/usr`, not pacman-owned) —
    added to the cleanup item.
  - Closed by the human on 2026-12-12 in a triage of stale items; not seen:
    `desktop`.

- [x] [P3] nvim: send-to-terminal REPL for plain Lua and `hyprctl repl`
  (iron.nvim or yarepl.nvim; pick one). Conjure has no stdio client for plain
  Lua, and its stdio client may not suit `hyprctl repl` (readline, needs a
  terminal; `hyprctl-remote repl` refuses without one). Targets: `rlwrap lua`,
  `luajit`, `fennel`, `hyprctl repl` on the desktop, `hyprctl-remote repl`
  from `node`.
  - Observable check: from a `.lua` buffer, send a line to `lua` on `node`
    and to `hyprctl repl` on `desktop`; the result shows in the REPL window.
    Same from `node` through `hyprctl-remote repl` once the gate key is set up.
  - Picked yarepl.nvim: REPLs are named, not one per filetype, so one Lua
    buffer can go to `lua`, `luajit`, `hyprctl repl` or `hyprctl-remote
    repl`. Done in `config/nvim/lua/plugins/repl.lua`: metas `lua`,
    `luajit`, `fennel`, `hypr`, `hypr_remote`, each only where its command
    exists; keys under `<leader>j` (free in LazyVim core and the extras
    enabled on either profile). Send is line by line; source writes a temp
    file and `dofile`s it, so a selection runs as one chunk (`hypr_remote`
    cannot source: the file would be on the node). yarepl's README says
    `Yarepl start!`; this version wants `Yarepl! start`.
  - Seen on `node` (h0, `sl0p`), yarepl f04d2de:
    - Headless, per REPL, send line 1 then source lines 2-3 of
      `print(1 + 2) / local x = 40 / print(x + 2)`: `lua` (Lua 5.5.1)
      `line: 3`, `chunk: 42`; `luajit` 2.1 the same; `fennel` 1.6.1 (Lua 5.4)
      the same in Fennel. Sending lines 2-3 line by line loses the local in
      lua and luajit (Lua 5.5 warns), fennel's REPL keeps it.
    - With a UI (nvim in a pty): yarepl loads on VeryLazy; `<leader>jl`
      gives `line: 3`; `<leader>jfj` and visual `Vj<leader>jf` give
      `chunk: 42`. `:messages` only E1568 (the pty does not answer nvim's
      background-colour query; not the config). `<leader>jo`'s picker was
      not driven, only its mapping (`Yarepl! start`) checked.
  - Seen from `node` to `desktop` (batman), with the human's go-ahead:
    `Yarepl! start hypr_remote`, then `<leader>jl` on `1 + 2` and on
    `_VERSION`: the REPL printed `3` and `Lua 5.5` (Hyprland embeds Lua 5.5).
  - Seen on `desktop` by the human, 2026-12-11: `<leader>jo`, pick `hypr`,
    `<leader>jl` on `1 + 2` prints `3`. Approved and closed.
- [x] [P2] nvim: Fennel support as a plugin spec (`lua/plugins/fennel.lua`,
  like `qml.lua`): Conjure (default client `conjure.client.fennel.nfnl`, plus
  the in-nvim Lua client), nfnl declared (it is in `lazy-lock.json` with no
  spec), and fennel-ls as the one Fennel server, installed by Mason
  (`ensure_installed`), like the other servers in this config. Mason
  installs fennel-ls through LuaRocks, so `luarocks` and a Lua must be on the
  machine (both are on `node`; check `desktop`). The Mason registry
  (2026-12-10) pins `0.2.1-1` while LuaRocks has `0.2.4-1`: try pinning
  `fennel-ls@0.2.4-1` in Mason; if that fails or `0.2.1` is too old, take
  nixpkgs' `fennel-ls` instead and set `mason = false`. Mason also has
  `fennel-language-server`, which is already installed on `node`; disable it.
  Optional: the Neovim docset for fennel-ls in
  `~/.local/share/fennel-ls/docsets/nvim.lua`. Also find out why Conjure is
  not installed although the `lang.clojure` extra is on.
  - Observable check, on `node` (untagged, so also on `desktop`): Mason
    shows fennel-ls installed and the version in use is recorded; a `.fnl`
    buffer attaches only fennel-ls; `<localleader>ee` on `(+ 1 2)` logs 3;
    the same in a `.lua` buffer evaluates in nvim; saving a `.fnl` file under
    a `.nfnl.fnl` root writes the `.lua`; `:messages` empty at start.
  - Conjure was missing on `node` because `tag-node/config/nvim/lazyvim.json`
    shadows the root one there and has no `lang.clojure` extra; not a bug.
    So this spec adds Conjure itself (on `desktop` it merges with the extra).
  - Done in `config/nvim/lua/plugins/fennel.lua`. Conjure restricted to
    `clojure`, `fennel`, `lua` (its default list also attaches to python,
    rust, sql, ruby, … and starts their REPLs: a change on `desktop`). In
    Fennel and Lua buffers Conjure's `K`/`gd` are off, so LSP hover and
    go-to-definition stay. fennel-ls pinned `fennel_ls@0.2.4-1` through
    mason-lspconfig with `mason = false` (else LazyVim queues the unversioned
    name first and gets 0.2.1-1); `fennel_language_server` disabled.
  - Seen on `node` (h0, `sl0p`), headless LazyVim in a scratch git project
    with a trusted `.nfnl.fnl` (trust removed after):
    - `.fnl` buffer: LSP clients `fennel_ls` (server_info `fennel-ls 0.2.4`)
      and copilot, no `fennel_language_server`; `K` = Hover, `gd` = Goto
      Definition (LSP); `\ee` on `(+ 1 2)` logs `3`; `:w` writes
      `lua/demo.lua` (`-- [nfnl] fnl/demo.fnl`, compiled body).
    - `.lua` buffer: lua_ls attached, `K`/`gd` LSP; `\eb` on
      `local x = 40 / return x + 2` logs `res = 42`.
    - `:messages` empty at start and after both.
    - Pin: after `:MasonUninstall fennel-ls`, a normal (UI, in a pty) start
      reinstalled `pkg:luarocks/fennel-ls@0.2.4-1`; `fennel-ls --version`
      0.2.4. Headless starts skip mason-lspconfig's `ensure_installed`.
      Caveat: Mason now lists 0.2.1-1 as an "update"; updating all in
      `:Mason` would downgrade it.
  - Not done: the optional fennel-ls Neovim docset.
  - Desktop, first start: fennel-ls did not install;
    `mason-lspconfig.settings` `ensure_installed` lacked `fennel_ls`. A later
    start installed it with no config change, so most likely the spec was
    not yet deployed then (pull / `rcm-sync` / `luarocks`); cause not
    confirmed.
  - `fennel-language-server` was still installed everywhere because
    `config/nvim/lua/plugins/random.lua` listed it for mason.nvim; that line
    is removed. Already-installed copies stay (disabled) until
    `:MasonUninstall fennel-language-server`. Seen on `node`: mason.nvim's
    `ensure_installed` no longer has it; a `.fnl` buffer still attaches only
    `fennel_ls` (plus copilot), `K`/`gd` LSP, `\ee` on `(+ 1 2)` logs `3`.
  - Seen on `desktop` by the human, 2026-12-11: fennel-ls 0.2.4-1 from
    Mason, only `fennel_ls` in a `.fnl` buffer, `\ee` on `(+ 1 2)` logs `3`,
    `\eb` in a `.lua` buffer evaluates, `K` is LSP hover, Clojure buffers
    still get Conjure. Approved and closed.
- [x] [P2] pacman: `fennel` on every machine, for a plain Fennel REPL
  outside nvim
  - From pacman (Arch extra), not mise/nix: both profiles may assume
    Arch-repo tools are installed globally, so this repo declares nothing.
    `fennel-ls` comes from Mason (see the nvim Fennel item); nixpkgs'
    `fennel-ls` 0.2.4 is the fallback if Mason's version is too old.
  - `node` (h0): declared in sovera1gn-n0des da14151 (incus_host dev tools,
    merged to `dev` as 740265f). `desktop`: `sudo pacman -S fennel`.
  - Seen on `node` (h0, `sl0p`), 2026-12-11: `pacman -Qi fennel` 1.6.1-3;
    `fennel --version` prints `Fennel 1.6.1 on PUC Lua 5.4`; the REPL
    evaluates `(+ 1 2)` to `3` (it suggests readline via luarocks for line
    editing; `rlwrap fennel` is untried).
  - Seen on `desktop` by the human, 2026-12-11: `fennel --version` runs and
    the REPL evaluates `(+ 1 2)`. Approved and closed.
  - Observable check, on both `desktop` and `node`: `fennel --version` runs
    and `fennel` starts a REPL that evaluates `(+ 1 2)`.
- [x] [P2] hypr: `.luarc.json` in `tag-desktop/config/hypr` so lua_ls
  knows the Hyprland API. Point `workspace.library` at
  `/usr/share/hypr/stubs` and declare the `hl` and `o` globals (omarchy's own
  repo does the same in its `.luarc.json`). Check first that rcm links a
  dotfile inside a config dir as `~/.config/hypr/.luarc.json`.
  - Observable check, on `desktop`: open `~/.config/hypr/bindings.lua` in
    nvim; `hl.unbind` hover shows the stub signature, completion after `hl.`
    lists the API, and no "undefined global `hl`/`o`" diagnostics.
  - 2026-12-11: rcm does not link dotfiles nested in a directory (`lsrc`
    omits the tracked `config/nvim/.neoconf.json`; it is absent from
    `~/.config/nvim`), so a `.luarc.json` here would never reach
    `~/.config/hypr`. Done nvim-side instead, in the untagged
    `config/nvim/lua/plugins/hypr-lua.lua`: a `.lua` file in a `config/hypr`
    dir gets its own lua_ls root, with the stubs library and the `hl`/`o`
    globals; off where no stubs dir exists, so a no-op on `node`.
  - Seen on `node` (h0), headless LazyVim with `g:hypr_stubs` pointed at
    `hl.meta.lua` extracted from Arch's hyprland-0.57.2-4 package (h0 has no
    Hyprland), on a `.config/hypr/bindings.lua`: lua_ls root is that dir,
    settings carry the stubs library and `{ "hl", "o" }`; hover on
    `hl.unbind` gives `fun(key: string):nil`; completion after `hl.` lists
    the API (48 items: `bind`, `config`, `dispatch`, `dsp`, …); a planted
    `surely_undefined_xyz()` is flagged `undefined-global`, `hl`/`o` are not.
    Without the override, no extra settings (the off path). An ordinary Lua
    buffer (`config/nvim/lua/config/options.lua`) keeps root
    `config/nvim`. `:messages` empty. stylua `--check` clean.
  - Seen on `desktop` by the human, 2026-12-11, with the real
    `/usr/share/hypr/stubs` and `~/.config/hypr/bindings.lua`: hover on
    `hl.unbind` shows the stub signature, completion after `hl.` lists the
    API, no undefined-global `hl`/`o` diagnostics. Approved and closed.
- [x] [P2] mise: omp upgrade blocked by aube's trust-downgrade check on
  `chromium-bidi@157.0.8090-0` (pinned by puppeteer-core 25.18.1); exclude
  exactly that version for `npm:@oh-my-pi/pi-coding-agent` in tag-node's
  h0.toml
  - Reviewed 2026-12-09: since 157.0.8080-0 (2026-09-30) chromium-bidi is
    published by Google's `chrome-devtools-npm` from Chromium (repo README:
    source moved to Chromium), without provenance; 10.4.0 was the one
    GitHub-OIDC release. Re-review each time puppeteer bumps the pin.
  - **Observable check (`node`, `sl0p` on h0):** `mise upgrade` exits 0 and
    `mise ls npm:@oh-my-pi/pi-coding-agent` shows 19.4.9; `omp --version`
    runs.

- [x] [P2] lane: `lane prune` clears Lanes no session will remove (follows
  the Lanes plan) (commit `6b48bc4`)
  - Claude Code runs its remove hook only when an interactive session exits,
    so Lanes of `claude -p` runs and subagents stay. `lane prune [-n]
    [--min-age <minutes>] [<repo>]` runs `lane rm` on each Lane that is
    clean, merged and on `feature-<lane>`, but keeps one that a process has
    as its working directory or in which a file changed within
    `--min-age` (60) minutes, and says why each Lane stays.
  - **Observable check (`node`, `sl0p` on h0):** `just test` passes,
    including the seven prune tests; after a headless `claude -p --worktree
    x` in a repo and an hour, `lane prune` removes `<repo>/x`, and `lane prune
    -n` before then keeps it for its recent change.
  - Observed on `node` (`sl0p`) 2026-12-08: a headless `claude -p --worktree
    prunecheck` in a repo left its Lane; `lane prune -n` kept it ("a file
    changed in the last 60 minutes"); `lane prune --min-age 0` removed the
    Lane and its branch. The hour itself was not waited out.
- [x] [P2] lane: `lane new` / `lane rm`, the tracer bullet of the Lanes
  plan (ticket 02) (commit `f1449f5`)
  - A Lane is a worktree under `~/projects/.agents/worktrees/<repo>/<lane>` on
    `feature-<lane>`, created from the main branch; the repo's `lane-setup` /
    `lane-teardown` (just, make or mise) run on create and remove.
  - **Observable check (`node`, `sl0p` on h0):** `just test` passes the bats
    suite; `lane new <repo> smoke` prints a path under the Lane root and
    `git -C ~/projects/<repo> worktree list` shows it on `feature-smoke`;
    `lane rm <repo> smoke` leaves neither the directory nor the branch;
    `git check-ignore` reports a file under `.agents/worktrees/` as ignored.
- [x] [P2] lane: copy `.worktreeinclude` files into a new Lane (Lanes
  plan, ticket 03) (commit `fbd9f40`)
  - Gitignored, untracked files in the Main checkout that match the Lane's
    `.worktreeinclude` (else the Main checkout's) are copied as plain files,
    symlinks resolved, before `lane-setup` runs.
  - **Observable check (`node`, `sl0p` on h0):** `just test` passes the bats
    suite, including the four `.worktreeinclude` tests.
- [x] [P2] lane: runtime isolation (Lanes plan, ticket 04) (commit `2cc9998`)
  - `lane project` names the compose project `<repo>-<lane>` (Main checkout:
    `<repo>`) from the path at each call; `lane compose` passes it as `-p`;
    `lane rm` removes the project's containers, volumes and networks.
  - **Observable check (`node`, `sl0p` on h0):** `just test` passes the bats
    suite, whose docker tests run two fixture Lanes side by side on
    different ports; afterwards `docker ps -a`, `docker volume ls` and
    `docker network ls` show nothing named `lanebats`.
- [x] [P2] lane: `lane ls` and safe removal (Lanes plan, ticket 05)
  (commit `f9b36fa`)
  - `lane ls [<repo>]` lists each Lane's repo, lane, branch and whether it is
    clean, merged (into main or origin's main) and pushed. `lane rm` keeps an
    unmerged Lane and says whether its commits are pushed or not.
  - **Observable check (`node`, `sl0p` on h0):** `just test` passes the bats
    suite; `lane ls` shows a table, or "no Lanes" when there are none.
- [x] [P2] lane: one running Lane on a fixed-port repo (Lanes plan,
  ticket 06) (commit `fe270c1`)
  - Before `up`, `start`, `restart` or `run`, `lane compose` reads the fixed
    host ports and container names from the compose config and refuses while
    another project's running container holds one, naming the Lane or Main
    checkout. Running containers are the lock; needs jq.
  - **Observable check (`node`, `sl0p` on h0):** `just test` passes the bats
    suite, including the four fixed-port tests.
- [x] [P2] lane: Claude Code hook adapter (Lanes plan, ticket 07)
  (commit `8007dc8`)
  - `lane-claude-hook create|remove` are Claude Code's `WorktreeCreate` and
    `WorktreeRemove` hooks over `lane new` and `lane rm`: a `--worktree`
    session or subagent gets a Lane with its `.worktreeinclude` files; on
    removal only a clean, merged Lane goes, anything else is kept with a
    non-zero exit. Subagent Lanes are never removed by Claude Code: `lane rm`.
  - `just claude-lane-hooks` registers both in `~/.claude/settings.json`.
  - **Observable check (`node`, `sl0p` on h0):** `just test` passes; after
    `just claude-lane-hooks`, `claude --worktree` in a repo opens a session
    whose cwd is under `~/projects/.agents/worktrees/<repo>/`, and `lane ls`
    lists it.

- [x] [P2] lane: a repo's own base branch, and a faster copy (Lanes plan,
  ticket 08) (commit `5b3d642`)
  - A committed `.lane` (git-config syntax, `[lane] base = dev`) names the
    branch Lanes are cut from and merged into, for repos on feature-* → dev →
    main. `lane new` copies the `.worktreeinclude` files in one batched `cp`.
  - **Observable check (`node`, `sl0p` on h0):** `just test` passes; in
    ein-bild-wordpress, once its `.lane` is on `dev`, `lane new
    ein-bild-wordpress x` cuts `feature-x` from `dev` and copies its ~15k
    WordPress files in about a second.

- [x] [P2] lane: copy what contentreich's tree holds (Lanes plan,
  ticket 09) (commit `71a1b88`)
  - Its `wordpress/wp-content/db.php` points at a container path, and some
    untracked directories are git repos of their own, which git lists as one
    entry each; both stopped `lane new`. Such a link is now copied as the link
    (and named), such a directory whole.
  - **Observable check (`node`, `sl0p` on h0):** `just test` passes; once
    contentreich's `.lane` is on `dev`, `lane new contentreich-wordpress x`
    copies its tree and `readlink` on the Lane's `wordpress/wp-content/db.php`
    shows the container path.

- [x] [P2] lane: find a make `lane-setup` without running anything (Lanes
  plan, ticket 10) (commit `01a585e`)
  - `make -n <target>` still runs recipe lines that mention `$(MAKE)`, so
    sovera1gn's recursive `lane-setup` failed the dry run and `lane new`
    reported "no lane-setup". Targets now come from make's rule database.
  - **Observable check (`node`, `sl0p` on h0):** `just test` passes; once
    sovera1gn's `.lane` is on `dev`, `lane new sovera1gn-n0des x` prints
    `make lane-setup` and ends with "Lane ready".

- [x] [P2] lane: Worktrunk (`wt`) drives the same Lanes (follows the
  Lanes plan) (commit `5da3d42`)
  - `config/worktrunk/config.toml` puts `wt` worktrees at the Lane path
    (`feature-x` → `~/projects/.agents/worktrees/<repo>/x`) and calls
    `lane setup` from its pre-start hook and `lane teardown` from its
    pre-remove hook. User hooks need no approval, so no repo ships a
    `.config/wt.toml`. Where `wt` is installed, `lane` keeps git's
    `worktrunk.default-branch` at a `.lane`'s base, and `lane setup --base`
    refuses a Lane `wt` cut from the wrong branch before it was set.
  - **Observable check (`node`, `sl0p` on h0):** `just test` passes, including
    the `wt` tests in `tests/lane-wt.bats`; after `just rcm-sync`, `wt switch
    --create feature-x` in a Lanes repo makes the Lane `lane ls` lists, and
    `wt remove feature-x` runs its `lane-teardown`.

- [x] [P2] mise: `path-dupes` names Bare installs (`pip --user`, `uv tool`,
  pipx, uv's own Pythons) as their own Providers, and lists every Bare install
  on PATH once, flagging broken ones (merge `25c804d`)
  - Decided 2026-12-05: Bare is a Provider kind, not a note on Unmanaged;
    open Bare installs do not change the exit code; Python installers only
    (cargo/go/gem/npm outside mise go to Backlog).
  - **Observable check (`node`, `sl0p`):** `f2py`, `numpy-config` and
    `cffi-gen-src` show as `pip` Providers, not Unmanaged; the Bare footer
    lists `oletools` as broken (python 3.13.16 is gone) with a mise `pipx:`
    suggestion, and `python3.11` as a uv Python; `--json` carries them; exit
    code unchanged (1, from the open Duplicates).
  - Observed on `node` (`sl0p`) 2026-12-05: `f2py`/`numpy-config` show as
    pip numpy, `cffi-gen-src` as pip cffi; footer lists 6 Bare installs,
    4 broken (oletools, msoffcrypto-tool, pcodedmp, cffi: python 3.13.16
    gone), oletools with `pipx:oletools` + a `pip uninstall` through the
    surviving 3.13.18 (`pip show oletools` there finds it); `python3.11` as
    uv python 3.11.15; `--json` has `.bare`; exit 1 as before. uv tool and
    pipx detection checked with fake installs via `UV_TOOL_DIR`/`PIPX_HOME`
    (none are installed for real). `desktop` check skipped by decision.
- [x] [P2] mise: `path-dupes` reports Commands with more than one Provider
  on `PATH` (mise, pacman, nix, Unmanaged) and suggests which copy to drop
  (merge `5f7ed9f`)
  - Glossary in `CONTEXT.md` (Command, Provider, Unmanaged, Duplicate, Winner,
    Shadowed, Accepted, Dependency). Untagged `local/bin/path-dupes`, stdlib
    Python; Accepted Duplicates in `config/path-dupes/accepted.d/*.toml`,
    layered by tag. Report only — it never removes anything.
  - **Observable check:** `just rcm-sync`; on `node` (this machine),
    `path-dupes` lists at least `uv` (mise / Unmanaged `/usr/local/bin` /
    pacman), `node` (mise / pacman `nodejs`, Dependency) and `claude` (two
    mise Providers) and exits 1; `gh` shows as Accepted; `--json` parses with
    `jq`; `git status` clean apart from the change. `desktop` still to be run.
  - Observed on `node` (`sl0p`) 2026-12-05: 13 Duplicates, 7 Accepted
    (`gh`; python ×5 and `node` from tag-node), exit 1, 0.8 s; `--json`
    parses; a wrong `winner` is re-flagged, a bad entry warns on stderr.
    30 shims of inactive mise tools (java, opentofu, yq) fall through to
    the system copy, so they are listed once, not as Duplicates.
    `RCM_PROFILE=desktop lsrc` links the tool and `base.toml`; not run there.
    `desktop` check skipped by decision (closed 2026-12-05).
- [x] [P2] transcripts: `vtt2md` turns a WebVTT call transcript into
  speaker-labelled Markdown (or JSONL) for reading and LLM post-processing
  (merge `7e2ead2`)
  - Glossary in `CONTEXT.md` (Transcript, Cue, Speaker, Turn, Paragraph,
    Backchannel). Stdlib Python, untagged `local/bin/vtt2md`; fixture in
    `samples/vtt2md/`.
  - Observed on `desktop` (batman, `sl0p`) 2026-12-04: fixture output equals
    `call.md` / `call.drop.md`; on a real 1h45m Teams call no `&#`, no wrapped
    line inside a Paragraph, 670 Turns → 517 with `--drop-backchannel`, 670
    `--json` lines parse with `jq`; bare run prints help; `-o`/`--output`
    refuse to write over a `.vtt`. `lsrc` with `RCM_PROFILE=node` links it.
    `node` runtime check skipped by decision.
- [x] [P2] atuin: `d3-atuin-search` browses atuin history in fzf, all authors
  by default, `--author` passed through to atuin (`731b21b`, `caf52dc`)
  - Works around atuinsh/atuin#3869: `atuin search -i` ignores `--author`.
    The script's header says so; drop it once the issue is fixed.
  - Observed on `node` (h0, `devops`) 2026-12-02, driven in tmux: `--help`
    prints usage; rows default 1320, `--author claude-code` 1265,
    `--author=devops` 55; Enter printed `nvim Makefile`; a multi-line commit
    command stayed one row and printed whole (NUL records); Esc prints nothing.
    `desktop` not checked (untagged `local/bin`, needs `fzf` there).
- [x] [P1] bash: atuin records interactive bash again; tirith disabled in the
  dotfiles (`947187c`, `73dce34`)
  - tirith enter mode accepts an empty line and runs the real command from its
    PROMPT_COMMAND hook, so bash-preexec never fires and atuin recorded no typed
    command (last `sl0p` bash entry 2026-11-28 11:45); preexec mode is blind
    next to atuin instead. The hook was sovera1gn-n0des' `90-tirith.sh`, dropped
    in its `3fd49bc`. No fragment loads tirith; 60-deas.sh gives the reasons
    (draft Issues 1-3, re-verified on tirith 0.5.0).
  - Observed on `node` (h0, `sl0p`) 2026-11-29, after a full
    `s0n-self-provision` (`failed=0`) on `73dce34`: rc.d holds `10-s0n.sh`,
    `20-hermes.sh`, `60-deas.sh` only; in a fresh pty bash
    `declare -F _tirith_enter _tirith_preexec` is empty and `echo <probe>` shows
    in `atuin search --author sl0p` with exit 0; the three `atuin hook
    claude-code` entries survived the converge's settings.json reconcile.
  - Not done: upstream report (`docs/upstream/tirith-bash-preexec.md`) is
    duplicate-searched but not filed. `desktop` not checked (tag-node only).
- [x] [P2] atuin: record the shell commands agents run (claude, hermes, omp,
  opencode) (`86f4f2a`)
  - `just atuin-agents` runs `atuin setup --only --no-import --agent-history`
    for whichever of the four are installed; the hooks/plugins land in each
    agent's own untracked config (`~/.claude/settings.json`,
    `~/.hermes/plugins/atuin/` + `hermes plugins enable`,
    `~/.omp/agent/extensions/atuin.ts`, `~/.config/opencode/plugins/atuin.ts`).
    pi deliberately left out.
  - Observed on `node` (h0, `sl0p`) 2026-11-28: recipe ran clean twice (no
    duplicate hooks); `echo atuin-probe-<agent>` run through each agent shows
    in `atuin search --author '$all-agent'` as `claude-code`, `hermes`, `omp`,
    `opencode`, exit 0; `git diff config/atuin` empty.
  - Not observed: the running `hermes-agent` gateway (needs a restart to load
    the plugin; only the CLI was probed), and the `desktop` profile.
- [x] [P2] gh: `gh` reads the seat's GitHub token per call, never exported (`6608572`)
  - From the sovera1gn-n0des handover (2026-11-12): `sl0p` on `h0` has
    `~/.config/s0n/secrets/github.token` (classic `repo` token on `a1auto1gg`,
    `secret_files:`). A `gh` wrapper on `~/.local/bin` sets `GH_TOKEN` from it
    for that one process, so shells, make, npm and the agents' other children
    never inherit it, and a re-seeded token applies on the next call. An
    explicit `GH_TOKEN` wins; a seat without the file falls through to `gh`'s
    own auth. Untagged: a pass-through wherever the file is absent.
  - Reaches what has `~/.local/bin` ahead of `/usr/bin`: interactive shells
    and hc terminals (login PATH). Not hermes (`PATH=/usr/local/bin:/usr/bin`,
    and `~/.config/s0n` is `InaccessiblePaths=` for it) — by design.
  - **Observable check (`node`, `sl0p`):** after `just rcm-sync`, `type -a gh`
    lists the wrapper first; `gh api user -q .login` answers `a1auto1gg`; the
    interactive shell has no `GH_TOKEN`; `GH_TOKEN=bogus gh api user` is
    refused (explicit wins); with `HOME` pointing at a dir without the file,
    `gh` falls back to its own auth. As `devops`, `gh api user` answers what
    it did before.
- [x] [P2] ssh: one alias per machine and account for herdr (`5aff5b0`)
  - `tag-desktop/ssh/config`: `agent-work` replaced by `h0-sl0p`, `h0-devops`,
    `h3-sl0p`, `h3-devops`, so hc and the herdr app name machines by host and
    account; `browser-cdp-push` defaults to `h0-sl0p`. `tag-node/ssh/config`:
    only `h3-sl0p`, no `devops` alias on nodes (it would hand `sl0p` on h0
    passwordless root on h3).
  - Observed on `node` (h0, `sl0p`) 2026-11-11: `ssh -G` on both files
    resolves each alias to the intended user and host, `h3-devops` is
    unknown on nodes; `bash -n browser-cdp-push` clean.
  - Not observed: the `desktop` half (`ssh h0-devops id -un`, `hc machine add
    h0-sl0p` named `h0-sl0p`); closed by the human without it.

- [x] herdr-core: declare the `hc` agent skill for node accounts (`bd63ca5`)
  - Upstream's stub in `tag-node/config/asm/skills.yml`,
    `github:herdrdev/herdr-core#master:skills/herdr-core` (the default branch is
    `master`, not `main`), for claude, opencode and pi. The binary stays out of
    this repo: the connecting client installs and updates it.
  - Observed on `node` (h0, `sl0p`) 2026-11-11: `make skills` → `failed=0`,
    re-run `changed=0`; `SKILL.md` installed for all three providers,
    byte-identical to upstream; a Claude started via `hc run --bg` answered
    `herdr-core=yes`.
- [x] [P1] herdr-core: hc terminals on h0 start without mise, so agents aren't found (`eda60c9`)
  - hc gives the core its launcher's environment; a laptop cold-starts it over
    non-interactive ssh, which activates no mise. Fixed by
    `tag-node/config/systemd/user/herdr-core.service`: login bash plus
    `~/.local/bin` → `hc server start`, then `hc server restart --fresh`
    (hc >= 0.1.20; restarts keep the environment from 0.1.19 on).
  - Observed on `node` (h0, `sl0p`) 2026-11-11, hc 0.1.20: after `systemctl
    --user restart herdr-core`, `hc`, `claude`, `pi`, `opencode`, `omp` resolve
    in hc terminals; `hc run --bg --name probe claude` started by bare name and
    answered; after `hc machine update agent-work` from the laptop (new core
    pid) the PATH held.
  - Not observed: a cold boot of h0. Other accounts need their own one-time
    `systemctl --user enable --now herdr-core.service`.

- [x] nvim: free the `f` motion, drop coc.nvim, sidekick on `node` (`8c19b51`)
  - fff.nvim keys moved to `<leader>F*`, its debug overlay off; coc.nvim removed;
    `lazyvim.plugins.extras.ai.sidekick` added to `tag-node`.
  - Observed on `node` 2026-10-24: headless start with empty `:messages`, bare
    `ff`/`fg` unmapped, `<leader>Ff`/`Fg` mapped, `:CocInfo` absent, sidekick
    finds `claude`, `opencode`, `tmux`.
