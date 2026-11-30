#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
QS_SOURCE="$REPO_DIR/config/quickshell"
QS_TARGET="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell"
MATUGEN_LINK="${XDG_CONFIG_HOME:-$HOME/.config}/matugen/templates/quickshell-colors.qml"
NIRI_SRC="$REPO_DIR/config/niri/shell.kdl"
NIRI_LINK="${XDG_CONFIG_HOME:-$HOME/.config}/niri/shell.kdl"

if [[ -L "$QS_TARGET" ]] && [[ "$(readlink -f "$QS_TARGET")" == "$QS_SOURCE" ]]; then
  rm -f "$QS_TARGET"
  echo "[ok] Symlink removido: $QS_TARGET"
else
  echo "[skip] $QS_TARGET não é um symlink para este repositório."
fi

if [[ -L "$MATUGEN_LINK" ]]; then
  rm -f "$MATUGEN_LINK"
  echo "[ok] Template symlink removido: $MATUGEN_LINK"
fi

if [[ -L "$NIRI_LINK" ]] && [[ "$(readlink -f "$NIRI_LINK")" == "$NIRI_SRC" ]]; then
  rm -f "$NIRI_LINK"
  echo "[ok] Niri symlink removido: $NIRI_LINK"
fi

latest_bak="$(ls -dt "${QS_TARGET}.bak."* 2>/dev/null | head -n 1 || true)"
if [[ -n "$latest_bak" ]]; then
  echo "[info] Backup encontrado: $latest_bak"
  echo "       Para restaurar: mv \"$latest_bak\" \"$QS_TARGET\""
fi
