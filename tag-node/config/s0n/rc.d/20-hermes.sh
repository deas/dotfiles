# hermes's managed scope (the keys every profile shares) for an interactive
# `hermes`: the units carry the same pointer, and a CLI started without it
# silently misses those keys. Only where the seat's home runs the gateway.
if [ -d "$HOME/.config/hermes-managed" ]; then
  export HERMES_MANAGED_DIR="$HOME/.config/hermes-managed"
fi
