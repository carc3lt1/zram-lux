#!/system/bin/sh
SKIPUNZIP=0

ui_print "========================================="
ui_print "  ZRAM Lux v1.2.0 — Instalador Dual"
ui_print "========================================="

if [ -n "$API" ] && [ "$API" -lt 34 ]; then
  abort "! Se requiere Android 14+ (API 34+) para el binario Lux incluido (detectado API $API)."
fi

if [ "$ARCH" != "arm64" ]; then
  abort "! Arquitectura no soportada ($ARCH). Este modulo requiere ARM64 (aarch64)."
fi

if [ ! -d /sys/block/zram0 ]; then
  abort "! No se detecto /sys/block/zram0 en este kernel."
fi

mem_kb=0
while read -r k v _; do
  if [ "$k" = "MemTotal:" ]; then
    mem_kb="$v"
    break
  fi
done < /proc/meminfo
mem_mb=$((mem_kb / 1024))
ui_print "- RAM detectada: ${mem_mb} MiB"

if [ -w /sys/block/zram0/recomp_algorithm ] && grep -qw zstd /sys/block/zram0/comp_algorithm 2>/dev/null; then
  ui_print "- Kernel compatible con ZRAM Multi-Comp (LZ4 caliente + ZSTD frio)"
else
  ui_print "- Kernel sin Multi-Comp/ZSTD (modo seguro: mem_limit + compactacion)"
fi

elegir_modo_root() {
  ui_print " "
  ui_print "Selecciona el tipo de root (espera 15s):"
  ui_print "  [Volumen +] Root nativo / permanente (activar al reiniciar)"
  ui_print "  [Volumen -] Root temporal (activar ahora mismo sin reiniciar)"

  local key_file="/dev/tmp_zram_key_$$"
  rm -f "$key_file"

  if command -v getevent >/dev/null 2>&1; then
    (
      exec </dev/null >/dev/null 2>&1
      (timeout 15 getevent -ql 2>/dev/null || getevent -ql 2>/dev/null) | while IFS= read -r line; do
        case "$line" in
          *KEY_VOLUMEUP*DOWN*)
            echo "nativo" > "$key_file"
            break
            ;;
          *KEY_VOLUMEDOWN*DOWN*)
            echo "temporal" > "$key_file"
            break
            ;;
        esac
      done
    ) &
    local listener_pid=$!

    local t=0
    while [ "$t" -lt 150 ]; do
      [ -s "$key_file" ] && break
      kill -0 "$listener_pid" 2>/dev/null || break
      sleep 0.1 2>/dev/null || sleep 1
      t=$((t + 1))
    done

    pkill -P "$listener_pid" 2>/dev/null
    kill "$listener_pid" 2>/dev/null
  fi

  local sel
  sel=$(cat "$key_file" 2>/dev/null)
  rm -f "$key_file"

  if [ "$sel" = "temporal" ]; then
    MODO_ROOT="temporal"
  else
    MODO_ROOT="nativo"
  fi
}

MODO_ROOT="nativo"
elegir_modo_root
echo "root_mode=$MODO_ROOT" > "$MODPATH/install_mode.txt"

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/bin/lux" 0 0 0755
set_perm "$MODPATH/bin/zram-ctl" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755

if [ "$MODO_ROOT" = "temporal" ]; then
  ui_print " "
  ui_print "-> Modo seleccionado: ROOT TEMPORAL (activacion en caliente)"

  ACTIVO="/data/adb/modules/zram_lux"
  if [ "$MODPATH" != "$ACTIVO" ]; then
    if [ -f "$ACTIVO/gobernador.pid" ]; then
      OLD_PID=$(cat "$ACTIVO/gobernador.pid" 2>/dev/null)
      [ -n "$OLD_PID" ] && kill "$OLD_PID" 2>/dev/null
      sleep 1
    fi
    mkdir -p "$ACTIVO"
    rm -f "$ACTIVO/bin/lux" "$ACTIVO/zram_gobernador.wasm" "$ACTIVO/zram_cli.wasm"
    cp -af "$MODPATH/." "$ACTIVO/"
    chmod 0755 "$ACTIVO/bin/lux" "$ACTIVO/bin/zram-ctl" "$ACTIVO/service.sh" "$ACTIVO/uninstall.sh"
  fi

  cat << 'TMPEOF' > /data/local/tmp/zram-lux-activar.sh
#!/system/bin/sh
exec /system/bin/sh /data/adb/modules/zram_lux/service.sh --ahora
TMPEOF
  chmod 0755 /data/local/tmp/zram-lux-activar.sh

  ui_print "- Iniciando ZRAM Lux + servidor LuxNet ahora mismo..."
  nohup /system/bin/sh "$ACTIVO/service.sh" --ahora </dev/null >/dev/null 2>&1 &
  sleep 2
  ui_print "- Listo. NO necesitas reiniciar."
  ui_print "- Si reinicias y reactivas root temporal, corre:"
  ui_print "  su -c /data/local/tmp/zram-lux-activar.sh"
else
  ui_print " "
  ui_print "-> Modo seleccionado: ROOT NATIVO (permanente)"
  ui_print "- Instalacion completa. Reinicia para activar ZRAM Lux."
fi
