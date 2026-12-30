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

compilar_aot() {
  local nombre="$1"
  local src="$2"
  local out="$3"
  local fuel="$4"
  local caps
  caps=$(grep -E '^[[:space:]]*pide[[:space:]]+' "$src" | awk '{print $2}' | sort -u | awk '{if(n++) printf ", "; printf "\"%s\"", $0}')
  cat << TOMLEOF > .lux_build.toml
[proyecto]
nombre = "${nombre}"
version = "${VERSION#v}"
entrada = "${src}"
salida = "${out}"

[limites]
max_memoria_mb = 64
max_combustible = ${fuel}

[seguridad]
permisos_permitidos = [${caps}]
TOMLEOF
  ./bin/lux construir --manifiesto .lux_build.toml --salida "$out" --aot --nivel 19
  rm -f .lux_build.toml
}

trap 'rm -f .lux_build.toml' EXIT

echo "[1/6] Compilando src/zram_gobernador.lux -> zram_gobernador.lxz (Cranelift AOT + Zstd-19)..."
compilar_aot zram_gobernador src/zram_gobernador.lux zram_gobernador.lxz 999999999999999999

echo "[2/6] Compilando src/zram_cli.lux -> zram_cli.lxz (Cranelift AOT + Zstd-19)..."
compilar_aot zram_cli src/zram_cli.lux zram_cli.lxz 50000000

echo "[3/6] Compilando src/zram_ia.lux -> zram_ia.lxz (Cranelift AOT + Zstd-19)..."
compilar_aot zram_ia src/zram_ia.lux zram_ia.lxz 500000000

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
  zram_gobernador.lxz
  zram_cli.lxz
  zram_ia.lxz
  webroot/index.html
  README.md
  LICENSE
)

if command -v zip >/dev/null 2>&1; then
  zip -9 "$OUT" "${ARCHIVOS[@]}"
else
  python3 - "$OUT" "${ARCHIVOS[@]}" << 'PYINNER'
import sys, zipfile
out = sys.argv[1]
files = sys.argv[2:]
with zipfile.ZipFile(out, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
    for f in files:
        zf.write(f, f)
PYINNER
fi

echo "[6/6] Listo:"
ls -lh "$OUT"
sha256sum "$OUT"
