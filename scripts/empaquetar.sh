#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

VERSION="$(grep '^version=' module.prop | cut -d= -f2)"
VCODE="$(grep '^versionCode=' module.prop | cut -d= -f2)"
OUT="dist/zram-lux-${VERSION}-arm64.zip"

if [ ! -x bin/lux ]; then
  echo "[!] Falta bin/lux ejecutable (copia el binario release ARM64 primero)."
  exit 1
fi

echo "[1/6] Compilando src/zram_gobernador.lux -> zram_gobernador.wasm..."
./bin/lux compilar src/zram_gobernador.lux -o zram_gobernador.wasm

echo "[2/6] Compilando src/zram_cli.lux -> zram_cli.wasm..."
./bin/lux compilar src/zram_cli.lux -o zram_cli.wasm

echo "[3/6] Compilando src/zram_ia.lux -> zram_ia.wasm..."
./bin/lux compilar src/zram_ia.lux -o zram_ia.wasm

echo "[4/6] Sincronizando update.json (${VERSION}, code=${VCODE})..."
cat << JSONEOF > update.json
{
  "version": "${VERSION}",
  "versionCode": ${VCODE},
  "zipUrl": "https://github.com/carc3lt1/zram-lux/releases/download/${VERSION}/zram-lux-${VERSION}-arm64.zip",
  "changelog": "https://raw.githubusercontent.com/carc3lt1/zram-lux/main/changelog.md"
}
JSONEOF

echo "[5/6] Generando $OUT..."
mkdir -p dist
rm -f "$OUT"

ARCHIVOS=(
  META-INF/com/google/android/update-binary
  META-INF/com/google/android/updater-script
  module.prop
  customize.sh
  service.sh
  uninstall.sh
  bin/lux
  bin/zram-ctl
  bin/zram-cronos
  bin/zram-ia
  bin/zram-hw
  bin/zram-juegos
  bin/zram-reposo
  src/zram_gobernador.lux
  src/zram_cli.lux
  src/zram_ia.lux
  zram_gobernador.wasm
  zram_cli.wasm
  zram_ia.wasm
  webroot/index.html
  README.md
  LICENSE
)

if command -v zip >/dev/null 2>&1; then
  zip -9 "$OUT" "${ARCHIVOS[@]}"
else
  python3 - "$OUT" "${ARCHIVOS[@]}" << 'PYEOF'
import sys, zipfile
out = sys.argv[1]
files = sys.argv[2:]
with zipfile.ZipFile(out, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
    for f in files:
        zf.write(f, f)
PYEOF
fi

echo "[6/6] Listo:"
ls -lh "$OUT"
sha256sum "$OUT"
