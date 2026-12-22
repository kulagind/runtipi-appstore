#!/bin/sh
# mise-init: install mise + tools on container start, then hand off to opencode.
set -e

export MISE_DATA_DIR=/root/.local/share/mise
export MISE_CONFIG_DIR=/root/.config/mise
export MISE_CACHE_DIR=/root/.cache/mise

if [ ! -x /root/.local/bin/mise ]; then
  echo "[mise-init] installing mise..."
  curl -fsSL https://mise.run | MISE_INSTALL_PATH=/root/.local/bin/mise sh \
    || echo "[mise-init] WARNING: mise install failed (offline?), continuing"
fi

if [ -x /root/.local/bin/mise ]; then
  echo "[mise-init] mise: $(/root/.local/bin/mise --version 2>/dev/null || echo '?')"
  # install tools from global config and /workspace/.mise.toml / .tool-versions
  mise install --yes || echo "[mise-init] WARNING: mise install failed, continuing"
  mise reshim || true
  export PATH="/root/.local/share/mise/shims:$PATH"
fi

if command -v opencode >/dev/null 2>&1; then
  exec opencode "$@"
fi
exec "$@"
