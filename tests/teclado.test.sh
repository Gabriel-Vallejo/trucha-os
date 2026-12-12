#!/usr/bin/env bash
# Prueba trucha-teclado con niri y fcitx5-remote falsos que apuntan lo que reciben.
set -euo pipefail
REPO=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
cat > "$T/niri" <<'EOF'
#!/bin/sh
echo "niri $*" >> "$LOG"
EOF
cat > "$T/fcitx5-remote" <<'EOF'
#!/bin/sh
case "$1" in
  -q) cat "$ESTADO" ;;
  --check) exit 0 ;;
  -g) printf '%s' "$2" > "$ESTADO"; echo "fcitx -g $2" >> "$LOG" ;;
esac
EOF
chmod +x "$T/niri" "$T/fcitx5-remote"
export PATH="$T:$PATH" LOG="$T/log" ESTADO="$T/estado"
printf 'Español' > "$ESTADO"
run() { bash "$REPO/dotfiles/.local/bin/trucha-teclado" "$@"; }
falla() { echo "FALLA: $*"; exit 1; }

[ "$(run actual)" = es ] || falla "actual debería ser es"
[ "$(run siguiente)" = us ] || falla "es -> us"
grep -q "niri msg action switch-layout 1" "$LOG" || falla "niri no recibió el índice 1"
grep -q "fcitx -g EE. UU." "$LOG" || falla "fcitx no cambió de grupo"
[ "$(run intl)" = intl ] || falla "poner intl"
[ "$(run siguiente)" = es ] || falla "intl -> es (vuelta)"
run zz 2>/dev/null && falla "un código desconocido debería fallar"
echo "teclado: ok"
