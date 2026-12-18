# Interactive bash config for s0n nodes — sourced from ~/.config/s0n/rc.d/.
#
# The node's ~/.bashrc is a seeded stub that sources every ~/.config/s0n/rc.d/*.sh
# in sort order and holds no configuration itself. That directory is shared:
#
#   10-s0n.sh    the node project's hooks — PATH, the forwarded-ssh-agent
#                warning, the opt-in keychain ssh-agent lifecycle
#   60-deas.sh   this file: everything that is taste rather than a hook
#   9x-*         reserved for a command gate (tirith), which MUST load last;
#                none is shipped — see "tirith" at the end of this file
#
# So `60-` is not decorative. Anything here that hooks PROMPT_COMMAND or the
# DEBUG trap (the prompt, fzf, zoxide, direnv, atuin) has to sit after PATH is
# set and before any gate that would trampoline the trap.
#
# tag-node only. Workstations keep their own arrangement and never source this.

# --- history -----------------------------------------------------------------
# NOTE: ignoreboth would also defeat tirith's TIRITH_BASH_PREEXEC_ENFORCE=1 (it
# needs a trustworthy `history 1`), should a tirith gate ever come back.
HISTCONTROL=ignoreboth
HISTSIZE=1000
HISTFILESIZE=2000
shopt -s histappend
shopt -s checkwinsize

# --- pagers, colors, aliases -------------------------------------------------
[ -x /usr/bin/lesspipe ] && eval "$(SHELL=/bin/sh lesspipe)"

if [ -x /usr/bin/dircolors ]; then
  if [ -r ~/.dircolors ]; then
    eval "$(dircolors -b ~/.dircolors)"
  else
    eval "$(dircolors -b)"
  fi
  alias ls='ls --color=auto'
  alias grep='grep --color=auto'
  alias fgrep='fgrep --color=auto'
  alias egrep='egrep --color=auto'
fi

alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'
alias alert='notify-send --urgency=low -i "$([ $? = 0 ] && echo terminal || echo error)" "$(history | tail -n1 | sed -e '\''s/^\s*[0-9]\+\s*//;s/[;&|]\s*alert$//'\'')"'

if [ -f ~/.bash_aliases ]; then
  . ~/.bash_aliases
fi

# --- completion --------------------------------------------------------------
if ! shopt -oq posix; then
  if [ -f /usr/share/bash-completion/bash_completion ]; then
    . /usr/share/bash-completion/bash_completion
  elif [ -f /etc/bash_completion ]; then
    . /etc/bash_completion
  fi
fi

# --- prompt ------------------------------------------------------------------
# starship owns PS1 and the window title when it is on PATH; a node without it
# keeps bash's default. The forwarded-ssh-agent warning is deliberately NOT here
# — 10-s0n.sh renders it into PROMPT_COMMAND so it survives whatever prompt is
# in use, including this one.
if command -v starship >/dev/null 2>&1; then
  eval "$(starship init bash)"
fi

# --- fzf ---------------------------------------------------------------------
# CTRL-R history, CTRL-T files, ALT-C cd, fuzzy completion. The package ships the
# files but NOTHING auto-sources them — bash-completion only lazy-loads
# completions, never key bindings. `fzf --bash` (fzf >= 0.48) emits both; the
# success-guard keeps an older distro fzf (no --bash flag) on its defaults.
if command -v fzf >/dev/null 2>&1; then
  if _deas_fzf="$(fzf --bash 2>/dev/null)"; then
    eval "$_deas_fzf"
  fi
  unset _deas_fzf
fi

# --- zoxide ------------------------------------------------------------------
# `z <frag>` jumps to a frecent dir, `zi` picks interactively. Probe like fzf so
# a machine without it silently keeps plain `cd`.
if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init bash)"
fi

# --- mise --------------------------------------------------------------------
# Full activation (cd hook) for interactive non-login shells — herdr terminals,
# tmux panes, nested bash — which never read /etc/profile.d/mise.sh and so only
# get shims: per-directory mise.toml [env] (e.g. ANSIBLE_VAULT_PASSWORD_FILE)
# would never load. Idempotent: in an ssh login shell, already activated by
# profile.d, it re-wires the same single hook. Before direnv, which chains onto
# PROMPT_COMMAND last.
if command -v mise >/dev/null 2>&1; then
  eval "$(mise activate bash)"
fi

# --- worktrunk ---------------------------------------------------------------
# `wt` is a shell function wrapping the binary, so `wt switch` can cd this
# shell into the worktree (the binary writes the target to a file the
# function reads) and `wt` gets tab completion. Not `wt config shell install`:
# that appends to ~/.bashrc, which is seeded and never edited. The wrapper
# only catches a bare `wt`; `git wt` or a binary path keeps the directory.
# Lanes come from config/worktrunk/config.toml; see docs/lanes.md in this repo.
if command -v wt >/dev/null 2>&1; then
  eval "$(wt config shell init bash)"
fi

# --- direnv ------------------------------------------------------------------
# Probed, never installed by us: the node project's own env comes from mise, but
# third-party checkouts ship an `.envrc` and expect the hook, and an un-hooked
# direnv is worse than none — the repo silently runs with the wrong env. So
# initialize whatever direnv the machine already has. `direnv allow` stays
# interactive by design; that trust prompt is the tool.
#
# After starship/zoxide on purpose: the hook chains onto PROMPT_COMMAND and must
# see theirs already in place (upstream's "put it last" — within this file).
if command -v direnv >/dev/null 2>&1; then
  eval "$(direnv hook bash)"
fi

# --- atuin -------------------------------------------------------------------
# SQLite-backed history with a full-screen CTRL-R / Up search. Probed like the
# rest: a machine without it keeps bash history and fzf's CTRL-R. Settings live
# in ~/.config/atuin/config.toml (untagged, so it reaches every profile).
#
# After fzf on purpose: both bind CTRL-R and the later bind wins, so atuin takes
# it while fzf keeps CTRL-T / ALT-C. Last of the hooks on purpose too: the init
# embeds bash-preexec, which wants to wrap the finished PROMPT_COMMAND (starship,
# mise, direnv) and keeps starship's DEBUG trap.
if command -v atuin >/dev/null 2>&1; then
  eval "$(atuin init bash)"
fi

# --- tirith ------------------------------------------------------------------
# DISABLED: deliberately not loaded. The binary is on the node, but since
# sovera1gn-n0des 3fd49bc (ADR-0042 amendment, 2026-11-29) whether a seat hooks
# it is ours to decide, and next to atuin no bash mode is worth loading. All
# re-verified on tirith 0.5.0 / atuin 18.25.1 / bash 5.3 on h0, 2026-11-29; the
# issue numbers are in docs/upstream/tirith-bash-preexec.md:
#   - Issue 1, preexec mode is blind: atuin's bash-preexec re-wraps
#     PROMPT_COMMAND every prompt, tirith reads that as tampering and degrades,
#     and a curl|bash line then passes with no finding. (Upstream #176, fixed in
#     0.4.0, is a different trigger; this one survives it.)
#   - Issue 3, enter mode costs atuin its history: Enter accepts an EMPTY line
#     and tirith runs the real command from its PROMPT_COMMAND hook (`builtin
#     eval`, the deferred delivery from upstream #14), so bash-preexec never sees
#     it and atuin records nothing. Bash history still fills (`history -s`).
#   - Issue 2, enter mode's gate has a hole anyway: an accept-line binding made
#     after `tirith init` (atuin's enter_accept, or a typed `bind`) runs a line
#     unchecked. Hence enter_accept = false in config/atuin/config.toml.
# tirith has no off switch (it ignores inherited disables, by design), so
# "disabled" means no fragment loads it. Agent tool calls never ran through an
# interactive hook, so they lose nothing. A shell started before the old
# 90-tirith.sh was removed still has it loaded until it is restarted.
# Re-enable once upstream fixes Issues 1 or 3, in its own 9x- fragment, after this file.

# --- browser-harness ---------------------------------------------------------
# The browser is NOT on this node — it is the real, logged-in Chrome on whichever
# workstation is in use, published here by `browser-cdp-push` (tag-desktop) over
# an ssh -R. That command owns this file and deletes it when the tunnel drops, so
# a MISSING file means "no browser", never a stale endpoint.
#
# Sourced rather than set statically because the value is not stable: Chrome
# refuses --remote-debugging-port on a default profile (M136+), so the real
# profile is reachable only via the chrome://inspect toggle, which re-rolls both
# the port and the browser uuid on every launch. It is BU_CDP_WS and not
# BU_CDP_URL because Chrome also stopped serving /json/* on that profile (M147+),
# and BU_CDP_URL's fallback resolves the ws path from LOCAL profile dirs, which
# this node has none of.
#
# An explicit endpoint also disables the harness's local-Chrome machinery, which
# on a headless node would otherwise try to launch a browser with no display.
#
# GOTCHA: the daemon inherits the env of whatever first started it and keeps that
# endpoint for its lifetime. After the workstation's Chrome restarts, re-run the
# push, re-source this, then `browser-harness --reload`.
# An `if` rather than a `&&` chain: this is the last line of the fragment, and a
# bare test would leave $? at 1 whenever no browser is published.
if [ -r "$HOME/.cache/browser-cdp.env" ]; then
  . "$HOME/.cache/browser-cdp.env"
fi
