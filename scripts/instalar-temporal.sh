#!/system/bin/sh
# Instalador standalone de ZRAM Lux para dispositivos con root temporal puro (sin KernelSU/APatch/Magisk)
# Uso:
#   su -c 'sh instalar-temporal.sh /sdcard/Download/zram-lux-v2.4.0-arm64.zip'
#   su -c 'sh instalar-temporal.sh --solo-zram /sdcard/Download/zram-lux-v2.4.0-arm64.zip'
#   su -c 'sh instalar-temporal.sh --detener'
#   su -c 'sh instalar-temporal.sh --desinstalar'

DEST="/data/adb/modules/zram_lux"
TMP_BASE="/data/local/tmp"
ACCION="instalar"
SOC_ACTIVO=1
ZIP_RUTA=""

if [ "$(id -u)" -ne 0 ]; then
  echo "[!] Este script requiere root."
  echo "    Ejecutalo con: su -c 'sh $0 /ruta/al/zram-lux-v2.4.0-arm64.zip'"
  exit 1
fi

while [ $# -gt 0 ]; do
  case "$1" in
    --solo-zram)  SOC_ACTIVO=0 ;;
    --con-soc)    SOC_ACTIVO=1 ;;
    --detener)    ACCION="detener" ;;
    --desinstalar) ACCION="desinstalar" ;;
    -h|--help)
      echo "Uso: su -c 'sh $0 [--con-soc|--solo-zram] [ruta_al_zip]'"
      echo "     su -c 'sh $0 --detener | --desinstalar'"
      exit 0
      ;;
    *) ZIP_RUTA="$1" ;;
  esac
  shift
done

detener_servicio() {
  if [ -x "$DEST/bin/zram-ctl" ] && [ -f "$DEST/luxnet.addr" ]; then
    "$DEST/bin/zram-ctl" cpu off >/dev/null 2>&1
    "$DEST/bin/zram-ctl" gpu off >/dev/null 2>&1
  fi
  if [ -f "$DEST/gobernador.pid" ]; then
    OLD_PID=$(cat "$DEST/gobernador.pid" 2>/dev/null)
    if [ -n "$OLD_PID" ] && kill -0 "$OLD_PID" 2>/dev/null; then
      kill "$OLD_PID" 2>/dev/null
      sleep 1
    fi
    rm -f "$DEST/gobernador.pid"
  fi
  if [ -f "$DEST/ia_watcher.pid" ]; then
    IA_PID=$(cat "$DEST/ia_watcher.pid" 2>/dev/null)
    [ -n "$IA_PID" ] && kill "$IA_PID" 2>/dev/null || true
    rm -f "$DEST/ia_watcher.pid"
  fi
  if [ -f "$DEST/reposo_watcher.pid" ]; then
    RW_PID=$(cat "$DEST/reposo_watcher.pid" 2>/dev/null)
    [ -n "$RW_PID" ] && kill "$RW_PID" 2>/dev/null
    rm -f "$DEST/reposo_watcher.pid"
  fi
  if [ -f "$DEST/juegos_watcher.pid" ]; then
    JW_PID=$(cat "$DEST/juegos_watcher.pid" 2>/dev/null)
    if [ -n "$JW_PID" ]; then
      for _p in /proc/[0-9]*; do
        [ -r "$_p/stat" ] || continue
        IFS= read -r _st < "$_p/stat" 2>/dev/null || continue
        _st="${_st##*) }"
        _st="${_st#* }"
        [ "${_st%% *}" = "$JW_PID" ] && kill "${_p#/proc/}" 2>/dev/null || true
      done
      kill "$JW_PID" 2>/dev/null || true
    fi
    rm -f "$DEST/juegos_watcher.pid" "$DEST/juego_activo.txt" "$DEST/juego_activo.txt.tmp"
  fi
}

if [ "$ACCION" = "detener" ]; then
  detener_servicio
  echo "[OK] ZRAM Lux detenido y valores stock de CPU/GPU restaurados."
  exit 0
fi

if [ "$ACCION" = "desinstalar" ]; then
  detener_servicio
  [ -x "$DEST/uninstall.sh" ] && /system/bin/sh "$DEST/uninstall.sh" >/dev/null 2>&1
  rm -rf "$DEST"
  rm -f "$TMP_BASE/zram-lux-activar.sh" "$TMP_BASE/zram-lux-ctl.sh" "$TMP_BASE/zram-lux-detener.sh" /dev/.zram_lux_stock
  echo "[OK] ZRAM Lux eliminado por completo."
  exit 0
fi

# Validaciones de entorno
ARCH=$(uname -m 2>/dev/null)
case "$ARCH" in
  aarch64|arm64) ;;
  *) echo "[!] Arquitectura no soportada ($ARCH). Se requiere ARM64 (aarch64)."; exit 1 ;;
esac

API=$(getprop ro.build.version.sdk 2>/dev/null)
if [ -n "$API" ] && [ "$API" -lt 34 ] 2>/dev/null; then
  echo "[!] Se requiere Android 14+ (API 34+). Detectado API $API."
  exit 1
fi

if [ ! -d /sys/block/zram0 ]; then
  echo "[!] No se detecto /sys/block/zram0 en este kernel."
  exit 1
fi

# Buscar ZIP automaticamente si no se paso por argumento
if [ -z "$ZIP_RUTA" ]; then
  for cand in ./zram-lux-*.zip ./dist/zram-lux-*.zip /sdcard/Download/zram-lux-*.zip "$TMP_BASE"/zram-lux-*.zip; do
    [ -f "$cand" ] && ZIP_RUTA="$cand"
  done
fi

if [ -z "$ZIP_RUTA" ] || [ ! -f "$ZIP_RUTA" ]; then
  echo "[!] No se encontro ningun archivo zram-lux-*.zip."
  echo "    Descarga la Release y ejecuta: su -c 'sh $0 /sdcard/Download/zram-lux-v2.4.0-arm64.zip'"
  exit 1
fi

STAGE="$TMP_BASE/.zram_lux_stage_$$"
rm -rf "$STAGE"
mkdir -p "$STAGE"

echo "[1/4] Extrayendo $ZIP_RUTA..."
if command -v unzip >/dev/null 2>&1; then
  unzip -qo "$ZIP_RUTA" -d "$STAGE"
elif command -v toybox >/dev/null 2>&1 && toybox unzip -h >/dev/null 2>&1; then
  toybox unzip -qo "$ZIP_RUTA" -d "$STAGE"
elif command -v busybox >/dev/null 2>&1; then
  busybox unzip -qo "$ZIP_RUTA" -d "$STAGE"
elif command -v python3 >/dev/null 2>&1; then
  python3 -c 'import sys,zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])' "$ZIP_RUTA" "$STAGE"
else
  rm -rf "$STAGE"
  echo "[!] No se encontro unzip, toybox unzip, busybox ni python3 para extraer el paquete."
  exit 1
fi

if [ ! -f "$STAGE/bin/lux" ] || { [ ! -f "$STAGE/zram_gobernador.lxz" ] && [ ! -f "$STAGE/zram_gobernador.wasm" ]; }; then
  rm -rf "$STAGE"
  echo "[!] El archivo ZIP no parece ser un paquete valido de ZRAM Lux."
  exit 1
fi

echo "[2/4] Instalando en $DEST (modo root temporal puro)..."
detener_servicio

mkdir -p /data/adb /data/adb/modules "$DEST"
chmod 0755 /data/adb /data/adb/modules "$DEST"
rm -f "$DEST/bin/lux" "$DEST/zram_gobernador.wasm" "$DEST/zram_cli.wasm" "$DEST/zram_ia.wasm" "$DEST/zram_gobernador.lxz" "$DEST/zram_cli.lxz" "$DEST/zram_ia.lxz"
cp -af "$STAGE/." "$DEST/"
rm -rf "$STAGE"

printf 'root_mode=temporal_puro\nsoc_activo=%s\n' "$SOC_ACTIVO" > "$DEST/install_mode.txt"
printf '%s\n' "$SOC_ACTIVO" > "$DEST/cpu_on.txt"
printf '%s\n' "$SOC_ACTIVO" > "$DEST/gpu_on.txt"
printf 'auto\n' > "$DEST/soc_perfil.txt"

chmod 0755 "$DEST/bin/lux" "$DEST/bin/zram-ctl" "$DEST/bin/zram-juegos" "$DEST/bin/zram-reposo" "$DEST/bin/zram-hw" "$DEST/service.sh" "$DEST/uninstall.sh"
chmod 0755 "$DEST/bin/"* 2>/dev/null || true

echo "[3/4] Creando atajos en $TMP_BASE..."
cat << 'ACTEOF' > "$TMP_BASE/zram-lux-activar.sh"
#!/system/bin/sh
exec /system/bin/sh /data/adb/modules/zram_lux/service.sh --ahora
ACTEOF

cat << 'CTLEOF' > "$TMP_BASE/zram-lux-ctl.sh"
#!/system/bin/sh
exec /data/adb/modules/zram_lux/bin/zram-ctl "$@"
CTLEOF

cat << 'DETEOF' > "$TMP_BASE/zram-lux-detener.sh"
#!/system/bin/sh
DEST="/data/adb/modules/zram_lux"
if [ -x "$DEST/bin/zram-ctl" ] && [ -f "$DEST/luxnet.addr" ]; then
  "$DEST/bin/zram-ctl" cpu off >/dev/null 2>&1
  "$DEST/bin/zram-ctl" gpu off >/dev/null 2>&1
fi
if [ -f "$DEST/gobernador.pid" ]; then
  PID=$(cat "$DEST/gobernador.pid" 2>/dev/null)
  [ -n "$PID" ] && kill "$PID" 2>/dev/null
  rm -f "$DEST/gobernador.pid"
fi
if [ -f "$DEST/ia_watcher.pid" ]; then
  IA_PID=$(cat "$DEST/ia_watcher.pid" 2>/dev/null)
  [ -n "$IA_PID" ] && kill "$IA_PID" 2>/dev/null || true
  rm -f "$DEST/ia_watcher.pid"
fi
if [ -f "$DEST/reposo_watcher.pid" ]; then
  RW_PID=$(cat "$DEST/reposo_watcher.pid" 2>/dev/null)
  [ -n "$RW_PID" ] && kill "$RW_PID" 2>/dev/null
  rm -f "$DEST/reposo_watcher.pid"
fi
if [ -f "$DEST/juegos_watcher.pid" ]; then
  JW_PID=$(cat "$DEST/juegos_watcher.pid" 2>/dev/null)
  if [ -n "$JW_PID" ]; then
    for _p in /proc/[0-9]*; do
      [ -r "$_p/stat" ] || continue
      IFS= read -r _st < "$_p/stat" 2>/dev/null || continue
      _st="${_st##*) }"
      _st="${_st#* }"
      [ "${_st%% *}" = "$JW_PID" ] && kill "${_p#/proc/}" 2>/dev/null || true
    done
    kill "$JW_PID" 2>/dev/null || true
  fi
  rm -f "$DEST/juegos_watcher.pid" "$DEST/juego_activo.txt" "$DEST/juego_activo.txt.tmp"
fi
if [ -r /dev/.zram_lux_mem_stock ]; then
  . /dev/.zram_lux_mem_stock
  [ -n "$dram_dir" ] && [ -n "$dram_min_orig" ] && [ -w "$dram_dir/min_freq" ] && echo "$dram_min_orig" > "$dram_dir/min_freq" 2>/dev/null
  [ -n "$vm_swap_orig" ] && [ -w /proc/sys/vm/swappiness ] && echo "$vm_swap_orig" > /proc/sys/vm/swappiness 2>/dev/null
  [ -n "$vm_vfs_orig" ] && [ -w /proc/sys/vm/vfs_cache_pressure ] && echo "$vm_vfs_orig" > /proc/sys/vm/vfs_cache_pressure 2>/dev/null
  [ -n "$ra_ruta" ] && [ -n "$ra_orig" ] && [ -w "$ra_ruta" ] && echo "$ra_orig" > "$ra_ruta" 2>/dev/null
fi
if [ -r /dev/.zram_lux_net_stock ]; then
  . /dev/.zram_lux_net_stock
  [ -n "$net_cc_orig" ] && [ -w /proc/sys/net/ipv4/tcp_congestion_control ] && echo "$net_cc_orig" > /proc/sys/net/ipv4/tcp_congestion_control 2>/dev/null
  [ -n "$net_ll_orig" ] && [ -w /proc/sys/net/ipv4/tcp_low_latency ] && echo "$net_ll_orig" > /proc/sys/net/ipv4/tcp_low_latency 2>/dev/null
  [ -n "$net_nsl_orig" ] && [ -w /proc/sys/net/ipv4/tcp_notsent_lowat ] && echo "$net_nsl_orig" > /proc/sys/net/ipv4/tcp_notsent_lowat 2>/dev/null
fi
echo "ZRAM Lux detenido."
DETEOF

chmod 0755 "$TMP_BASE/zram-lux-activar.sh" "$TMP_BASE/zram-lux-ctl.sh" "$TMP_BASE/zram-lux-detener.sh"

echo "[4/4] Iniciando ZRAM Lux + servidor LuxNet en caliente..."
rm -f "$DEST/luxnet.addr"
nohup /system/bin/sh "$DEST/service.sh" --ahora </dev/null >/dev/null 2>&1 &

ESTADO_OUT=""
i=0
while [ "$i" -lt 12 ]; do
  sleep 1
  if [ -s "$DEST/luxnet.addr" ]; then
    ESTADO_OUT=$("$DEST/bin/zram-ctl" estado 2>/dev/null)
    case "$ESTADO_OUT" in *'"ok":true'*) break ;; esac
  fi
  i=$((i + 1))
done

echo ""
echo "=== ESTADO EN VIVO ==="
if [ -n "$ESTADO_OUT" ]; then
  echo "$ESTADO_OUT"
else
  echo "[!] Aun iniciando; consulta en unos segundos con: su -c $TMP_BASE/zram-lux-ctl.sh estado"
fi
echo ""
cat << 'CRONEOF' > /data/local/tmp/zram-lux-cronos.sh
#!/system/bin/sh
exec /data/adb/modules/zram_lux/bin/zram-cronos zram-ia "$@"
CRONEOF
chmod 0755 /data/local/tmp/zram-lux-cronos.sh
echo "Atajos disponibles:"
echo "  Control CLI : su -c '$TMP_BASE/zram-lux-ctl.sh estado'"
echo "  Reactivar   : su -c '$TMP_BASE/zram-lux-activar.sh'  (tras reiniciar y recuperar temp-root)"
echo "  Detener     : su -c '$TMP_BASE/zram-lux-detener.sh'"
