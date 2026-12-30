#!/system/bin/sh
SKIPUNZIP=0

ui_print "========================================="
_ZVER=$(sed -n 's/^version=//p' "$MODPATH/module.prop" 2>/dev/null | head -n 1)
ui_print "  ZRAM Lux ${_ZVER:-v2.7.2} — ZRAM + CPU + GPU"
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
  ui_print "- ZRAM: Multi-Comp LZ4 + ZSTD disponible"
else
  ui_print "- ZRAM: Modo seguro (mem_limit + compactacion)"
fi

if [ -w /dev/cpuctl/top-app/cpu.uclamp.min ]; then
  ui_print "- CPU: EAS UCLAMP disponible"
else
  ui_print "- CPU: UCLAMP no detectado (se omitira)"
fi

if [ -w /sys/kernel/ged/hal/custom_upbound_gpu_freq ]; then
  ui_print "- GPU: Backend MediaTek GED detectado"
elif [ -w /sys/class/kgsl/kgsl-3d0/devfreq/max_freq ]; then
  ui_print "- GPU: Backend Adreno KGSL detectado"
elif ls /sys/class/devfreq/*gpu*/max_freq /sys/class/devfreq/*mali*/max_freq >/dev/null 2>&1; then
  ui_print "- GPU: Backend devfreq generico detectado"
else
  ui_print "- GPU: Sin backend escribible (solo telemetria/omitido)"
fi

leer_tecla_vol() {
  local key_file="/dev/tmp_zram_key_$$"
  rm -f "$key_file"

  if command -v getevent >/dev/null 2>&1; then
    (
      exec </dev/null >/dev/null 2>&1
      (timeout 15 getevent -ql 2>/dev/null || getevent -ql 2>/dev/null) | while IFS= read -r line; do
        case "$line" in
          *KEY_VOLUMEUP*DOWN*)
            echo "up" > "$key_file"
            break
            ;;
          *KEY_VOLUMEDOWN*DOWN*)
            echo "down" > "$key_file"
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

  TECLA_SEL=$(cat "$key_file" 2>/dev/null)
  rm -f "$key_file"
  [ -z "$TECLA_SEL" ] && TECLA_SEL="up"
}

ui_print " "
ui_print "[1/2] Selecciona el tipo de root (15s):"
ui_print "  [Volumen +] Root nativo / permanente (activar al reiniciar)"
ui_print "  [Volumen -] Root temporal (activar ahora mismo sin reiniciar)"
leer_tecla_vol
if [ "$TECLA_SEL" = "down" ]; then
  MODO_ROOT="temporal"
  ui_print "  -> Root temporal seleccionado"
else
  MODO_ROOT="nativo"
  ui_print "  -> Root nativo seleccionado"
fi

# Pausa breve para que soltar la tecla anterior no dispare la segunda pregunta
sleep 1

ui_print " "
ui_print "[2/2] Modulos opcionales de CPU y GPU (15s):"
ui_print "  [Volumen +] Activar CPU + GPU en modo Auto inteligente (recomendado)"
ui_print "  [Volumen -] Solo ZRAM (CPU/GPU apagados; activables en WebUI)"
leer_tecla_vol
if [ "$TECLA_SEL" = "down" ]; then
  SOC_ACTIVO=0
  ui_print "  -> Solo ZRAM (CPU y GPU apagados por defecto)"
else
  SOC_ACTIVO=1
  ui_print "  -> ZRAM + CPU + GPU activos (perfil Diario)"
fi

printf 'root_mode=%s\nsoc_activo=%s\n' "$MODO_ROOT" "$SOC_ACTIVO" > "$MODPATH/install_mode.txt"
printf '%s\n' "$SOC_ACTIVO" > "$MODPATH/cpu_on.txt"
printf '%s\n' "$SOC_ACTIVO" > "$MODPATH/gpu_on.txt"
printf 'auto\n' > "$MODPATH/soc_perfil.txt"

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/bin/lux" 0 0 0755
set_perm "$MODPATH/bin/zram-reposo" 0 0 0755
set_perm "$MODPATH/bin/zram-ctl" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755

REINICIAR_ZYGOTE=0
if [ "$MODO_ROOT" = "temporal" ]; then
  ui_print " "
  ui_print "-> Aplicando en modo ROOT TEMPORAL (en caliente)..."

  ACTIVO="/data/adb/modules/zram_lux"
  if [ "$MODPATH" != "$ACTIVO" ]; then
    if [ -f "$ACTIVO/gobernador.pid" ]; then
      OLD_PID=$(cat "$ACTIVO/gobernador.pid" 2>/dev/null)
      [ -n "$OLD_PID" ] && kill "$OLD_PID" 2>/dev/null
      sleep 1
    fi
    mkdir -p "$ACTIVO"
    rm -f "$ACTIVO/bin/lux" "$ACTIVO/zram_gobernador.wasm" "$ACTIVO/zram_cli.wasm" "$ACTIVO/zram_ia.wasm" "$ACTIVO/zram_gobernador.lxz" "$ACTIVO/zram_cli.lxz" "$ACTIVO/zram_ia.lxz"
    cp -af "$MODPATH/." "$ACTIVO/"
    chmod 0755 "$ACTIVO/bin/lux" "$ACTIVO/bin/zram-ctl" "$ACTIVO/bin/zram-juegos" "$ACTIVO/bin/zram-reposo" "$ACTIVO/service.sh" "$ACTIVO/uninstall.sh" 2>/dev/null
chmod 0755 "$MODPATH/bin/zram-cronos" "$MODPATH/bin/zram-ia" "$MODPATH/bin/zram-hw" "$MODPATH/bin/zram-juegos" 2>/dev/null
  fi

  cat << 'TMPEOF' > /data/local/tmp/zram-lux-activar.sh
#!/system/bin/sh
exec /system/bin/sh /data/adb/modules/zram_lux/service.sh --ahora
TMPEOF
  chmod 0755 /data/local/tmp/zram-lux-activar.sh

  ui_print "- Iniciando ZRAM Lux + servidor LuxNet ahora mismo..."
  nohup /system/bin/sh "$ACTIVO/service.sh" --ahora </dev/null >/dev/null 2>&1 &
  # Pausa para iniciar service.sh y evitar que soltar Volumen - dispare el siguiente paso
  sleep 3
  ui_print " "
  ui_print "[Opcional] Reinicio rapido de Android (15s):"
  ui_print "  [Volumen +] Omitir reinicio (por defecto, sin cerrar apps)"
  ui_print "  [Volumen -] Reinicio rapido (solo Zygote; conserva kernel y temp-root)"
  leer_tecla_vol
  if [ "$TECLA_SEL" = "down" ]; then
    REINICIAR_ZYGOTE=1
    ui_print "  -> Reinicio rapido (solo Zygote) programado al finalizar"
  else
    ui_print "  -> Listo. NO necesitas reiniciar."
  fi
else
  ui_print " "
  ui_print "-> Instalacion completa (Root nativo). Reinicia para activar."
fi

# Hotfix v2.0.1: permisos ejecutables + preservar Caja Negra SQLite en OTA
for b in lux zram-ctl zram-cronos zram-ia zram-hw; do
  if [ -f "$MODPATH/bin/$b" ]; then
    set_perm "$MODPATH/bin/$b" 0 0 0755 2>/dev/null || chmod 0755 "$MODPATH/bin/$b"
  fi
done
[ -f "$MODPATH/webroot/index.html" ] && (set_perm "$MODPATH/webroot/index.html" 0 0 0644 2>/dev/null || chmod 0644 "$MODPATH/webroot/index.html")
for dbf in zram_lux.db zram_lux.db-wal zram_lux.db-shm; do
  if [ -f "/data/adb/modules/zram_lux/$dbf" ] && [ ! -f "$MODPATH/$dbf" ]; then
    cp -af "/data/adb/modules/zram_lux/$dbf" "$MODPATH/$dbf" 2>/dev/null || true
  fi
done


for iaf in ia.key ia_modelo.txt ia_auto.txt ia_tuning.txt ia_intervalo_min.txt ia_memoria.txt juegos_extra.txt reposo_cfg.txt reposo_ignorar.txt; do
  if [ -f "/data/adb/modules/zram_lux/$iaf" ] && [ ! -f "$MODPATH/$iaf" ]; then
    cp -af "/data/adb/modules/zram_lux/$iaf" "$MODPATH/$iaf" 2>/dev/null || true
  fi
done
[ -f "$MODPATH/ia.key" ] && chmod 0600 "$MODPATH/ia.key" 2>/dev/null || true

if [ "$MODO_ROOT" = "temporal" ] && [ "$REINICIAR_ZYGOTE" -eq 1 ]; then
  ui_print " "
  ui_print "-> Aplicando reinicio rapido (solo Zygote) en 5 s..."
  ui_print "   (Conserva kernel, root temporal y ZRAM Lux activo)"
  nohup /system/bin/sh -c 'sleep 5; setprop ctl.restart zygote' </dev/null >/dev/null 2>&1 &
fi
