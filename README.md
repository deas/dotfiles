
dotfiles on steroids
===================

... based on [rcm](https://github.com/thoughtbot/rcm), [thoughtbot dotfiles](https://github.com/thoughtbot/dotfiles)  and [antigen](https://github.com/zsh-users/antigen)



tl;dr install
------------
Clone (or fork):
```
git clone git://github.com/deas/dotfiles.git ~/dotfiles
cd dotfiles
git submodule update --init --recursive
just rcm-sync
```

`just rcm-sync` is the entrypoint everywhere — typed on a workstation, and run
by a configuration-management layer on a provisioned server. It is `rcup` with
this repo's `rcrc`, and once it has run, `~/.rcrc` is a link to that file, so a
bare `rcup` works too. Keep the recipe non-interactive; `just rcm-clean` is the
separate, prompting sweep for symlinks left dangling by a source that moved.

Profiles (rcm tags)
------------
The repo serves two kinds of machine. rcm's tag directories pick which:

| Where | Selected by | Gets |
| --- | --- | --- |
| untagged root | always | universal config — git, shell-agnostic CLI tooling, `bin/`, editors |
| `tag-desktop/` | `TAGS="desktop"` | omarchy/Hyprland GUI, workstation-only rc files and helpers |
| `tag-node/` | `TAGS="node"` | headless server additions |
| `tag-user-<login>/` | login name | per-account additions — orthogonal to the profile |
| `host-batman/`, `host-robin/` | hostname | per-machine overrides — orthogonal to tags |

**The machine recognizes itself.** `rcrc` sets `TAGS` by reading
`/etc/os-release`: the workstations run Omarchy (`ID=omarchy`) and take
`desktop`; everything else takes `node`. Nothing per-user selects the *profile*,
so every account on a host resolves to the same one — including service and
agent accounts that never log in interactively.

**Per-user overlay.** On top of that profile, `rcrc` appends `user-$(id -un)`,
so an account named `sl0p` also picks up `tag-user-sl0p/` if that directory
exists — rcm skips a tag with no directory, so most accounts get nothing extra.
Use it for config that should follow one login onto every machine it has;
reach for `$HOME/dotfiles-user` instead (see `DOTFILES_DIRS` in `rcrc`) when the
divergence belongs to a single provisioned account rather than to you. Keep
`tag-user-*/` file paths disjoint from `tag-desktop/` and `tag-node/`: rcm
documents that host dirs beat tags and tags beat the untagged root, but not
which of two *tags* wins the same path.

The polarity is deliberate: desktop must be *proven*, and anything unrecognized
falls to `node`. A desktop mistaken for a node merely loses its GUI config,
whereas a node mistaken for a desktop would take `tag-desktop/`'s
`ForwardAgent` ssh config, its `ansible-vault-pass` shim and its user units.
See [`tag-node/README.md`](tag-node/README.md).

Override for a one-off or an odd machine — a headless box that is not Omarchy
but *is* your workstation, say:

```
RCM_PROFILE=desktop just rcm-sync
```

**Adding config:** default to the untagged root. Move it under `tag-desktop/`
only if it needs a GUI/session, or would be useless or harmful on a server.

Packages (mise and nix)
------------
Two package planes, both declared here, both layered by the same rcm tags. A
machine gets the union of the layers its profile resolves — which is why a tool
is added by dropping a *fragment* in the right directory, never by running an
imperative install that only this machine remembers.

| | Where it is declared | Materialize | Remove |
| --- | --- | --- | --- |
| **mise** — exact-version toolchains, language runtimes, agent CLIs | `mise.toml`, `config/mise/conf.d/*.toml`, `tag-*/config/mise/conf.d/*.toml` | `mise install` | drop the line **and** `mise uninstall <tool> --all` |
| **nix** — the self-service long tail from nixpkgs | `config/nix/env/pkgs.d/*.nix` + the same path under `tag-*/` | `just nix-sync` | drop the line → `just nix-sync` |

**The removal column is the real difference.** mise does not own its set, so a
deleted line only stops *activating* a tool that stays on disk. The nix env is
one `buildEnv` in a single profile entry, so a sync adds and removes together —
and `nix profile rollback` undoes a step.

A nix fragment is a function from `pkgs` to a package list, and its filename is
its layer:

```nix
# tag-node/config/nix/env/pkgs.d/50-node.nix
pkgs: with pkgs; [
  cloc
]
```

Keep filenames distinct per layer — two layers with the same name means one
wins rather than both merging. `just nix-sync` prints which layers it resolved.

Three things about the nix plane that are not obvious, all of them mechanical:

- **`config/nix/env/flake.nix` and `flake.lock` are excluded from rcm** (see
  `rcrc`). They are the env's source, not dotfiles: `just nix-sync` copies them,
  with the fragments rcm composed, into `~/.local/state/dotfiles/nix-env` and
  installs from there. nix resolves a symlink found inside its store copy of a
  flake *against that copy*, so a linked `flake.nix` fails with
  `path '/nix/store/...-source/home/...' does not exist`.
- **`flake.lock` is the pin** and belongs in a commit — it is what makes two
  machines resolve the same packages. Bump it deliberately with `just
  nix-update`, never as a side effect of a sync.
- **`nix-sync` is not chained into `rcm-sync`.** `rcm-sync` has to stay fast and
  non-interactive for provisioning; this one builds and fetches. On a fresh
  machine run it after `just rcm-sync` — the same second step `mise install`
  needs. A machine without nix skips cleanly.

nix is a per-node grant, not a given: a server has it only where the
provisioning layer installed the daemon and put the account in `nix-users`.

Browser (browser-harness)
------------

`browser-harness` (declared in `tag-node/config/mise/conf.d/h0.toml`) lets an
agent drive a real browser over one CDP websocket. The browser is **not on the
node**: a node is headless, and the point of this setup is your *logged-in*
Chrome. So the browser stays on whichever workstation you are using, and the
workstation publishes it to the node:

```
batman | robin                                    node
  real Chrome, chrome://inspect ticked
  DevToolsActivePort -> <port>, <ws path>
  browser-cdp-push  ──ssh -R 9222:127.0.0.1:<port>──▶  127.0.0.1:9222
       └── owns the lifetime of ─────────────────────▶  ~/.cache/browser-cdp.env
                                                        (BU_CDP_WS, sourced by 60-deas.sh)
```

Run `browser-cdp-push` (`tag-desktop/local/bin/`) on the workstation and leave it
open; Ctrl-C revokes the tunnel and deletes the env file. It is foreground on
purpose — a CDP connection to a logged-in profile is full control of your
authenticated browser, and any process running as your user on the node can reach
the forwarded port, so the window lasts exactly as long as you are there.

Three Chrome behaviours explain why it looks like this, and why nothing simpler
works:

- **M136+** ignores `--remote-debugging-port` on the default user-data-dir, so a
  real profile is only reachable through the `chrome://inspect` toggle — which
  gives an *ephemeral* port. Nothing static to forward, hence a script.
- **M147+** stops serving `/json/*` on that profile, so `BU_CDP_URL` cannot
  resolve a websocket from the node (its 404 fallback reads *local* profile
  dirs). Hence `BU_CDP_WS`, built from line 2 of `DevToolsActivePort`.
- The harness's own discovery aborts on a headless node before it ever probes
  9222, and then tries to *launch* a browser. An explicit endpoint turns all of
  that off.

Because the ws URL carries a per-launch browser uuid, and the harness daemon
keeps the endpoint it was started with: after the workstation's Chrome restarts,
re-run the push, re-source the env, then `browser-harness --reload`.

The agent-facing skill is generated by the CLI, so it is a recipe rather than a
file here — `just browser-harness-skill`, re-run after the tool upgrades.

Google Workspace (gws)
------------

Three things here name the `gws` CLI, and they sit in three different places on
purpose:

| What | Where | Owner |
| --- | --- | --- |
| the binary | `tag-node/config/mise/conf.d/h0.toml` | this repo |
| the 22 `gws-*` skills | `tag-node/config/asm/skills.yml` | this repo |
| the credential | the estate vault, reconciled on `--tags gws` | the node |

`gwscli`, Google's official CLI, is declared in the same mise file and is a
separate tool: it reads neither the `gws` credential nor its skills. Each seat
signs in by itself with `gwscli auth setup` and `gwscli auth login`.
Its agent skill ships inside the binary: `just gwscli-skill` installs it, re-run
after the CLI updates.

The credential is the odd one out, and it has to be: it is a live Google grant,
and this repo is public. So what lives here is the *interactive* half, which is
the half no converge can do — `gws-reauth` (`local/bin/gws-reauth`, run it with
no arguments for the usage).

```sh
gws-reauth capture ~/Downloads/client_secret.json   # where a browser is
gws-reauth status                                   # as the seat
gws-reauth handover                                 # as the seat, once
```

**Capture runs on your workstation, not on the node.** A refresh token is bound
to the OAuth *client*, not to a machine, so the grant is portable — you consent
where the browser already is and carry three values to the vault. The
alternative is tunnelling a loopback port into the seat's home, against a race:
`gws auth login` binds `127.0.0.1:0`, so the port is OS-assigned and unknowable
in advance. `capture` works in a scratch config dir and removes it, so it cannot
disturb a live `~/.config/gws` even if you run it in the wrong place.

**`handover` exists because of a precedence trap.** gws reads `credentials.enc`
(source 3) before `credentials.json` (source 4), so on a home that has ever run
`gws auth login` by hand, a provisioned credential is simply inert. `gws auth
logout` hands authority over — and since that is irreversible without another
consent, `handover` refuses to run unless a reconciled `credentials.json` is
already in place.

**The bit worth knowing before you rely on any of it:** Google expires refresh
tokens after exactly 7 days for an External OAuth app whose consent screen is
still in `Testing`, and Gmail scopes are *restricted*, so publishing costs
verification plus a CASA assessment. If you find yourself re-running `capture`
weekly, that is why. `capture` also diffs the granted scopes against the set
recorded in the script, so a grant that silently widens is reported rather than
stored.

misc
------------
- Markdown → PDF: `md2pdf` (`local/bin/md2pdf`, `md2pdf -h`) — pandoc plus
  either headless Chromium (default) or typst via `-e typst`, no LaTeX engine.
  Styled by `config/md2pdf/print.css` and `print.typ`, which a project
  overrides by keeping its own `docs/print.css` or `docs/print.typ`. The
  script's header records what each engine was measured to produce
- Terminal recordings → GIF: `render-recordings` (`local/bin/render-recordings`)
  renders a repo's `assets/*.cast`, or the files you name, in the brand colours
  and JetBrains Mono. The argocd-conductr repo's `make render-recordings`
  calls it
- Who pushed to main: `foreign-pushes <organisation>` (`foreign-pushes -h`)
  lists pushes, force-pushes and merges to a GitHub organisation's main
  branches that the signed-in `gh` account did not make. For private repos on
  the Free plan, where GitHub protects no branch
- Tickets of several repos: `ticket-view` (`local/bin/ticket-view`) opens one
  [Backlog.md](https://github.com/MrLesk/Backlog.md) view of the repos listed
  under `projects:` in `~/.config/ticket-view/backlog.config.yml`.
  `~/.config/ticket-view` is a link to the folder you keep that file in; the
  first run asks for the folder and makes the link. It takes a free port at
  each start; `ticket-view --port 8420` asks for a fixed one, and if that is
  taken the tool warns and uses another
- Files named in Tickets: Backlog.md links those under `references`, but not
  those under `documentation` or in the text. `misc/backlog-file-links/` is a
  browser extension that links them too, on `127.0.0.1` and on private IPv4
  addresses (the LAN), not by host name. Load it in
  Chromium or Brave with
  `--load-extension=~/dotfiles/misc/backlog-file-links` in
  `~/.config/chromium-flags.conf` or `~/.config/brave-flags.conf`. Add it to an
  existing `--load-extension` line after a comma, and restart the browser. It
  has to be this path: the browser does not run it through rcm's links. It is
  written against Backlog.md 2.1.1: check it when that version moves
- [Powerline fonts](https://github.com/powerline/fonts)
- [Setting up Windows Subsystem for Linux with zsh + oh-my-zsh + ConEmu](https://blog.joaograssi.com/windows-subsystem-for-linux-with-oh-my-zsh-conemu/)
- [Powerline fonts in crostini](https://www.reddit.com/r/Crostini/comments/9blkjv/powerline_fonts_in_the_crostini_terminal/)
- [zplug](https://github.com/zplug/zplug) appears to have a forkbomb issue on WSL
- [git submodule cheats](https://devconnected.com/how-to-add-and-update-git-submodules/)
