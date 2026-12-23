#!/system/bin/sh
SKIPUNZIP=0

ui_print "========================================="
ui_print "  ZRAM Lux v1.1.0 — Instalador Universal"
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
  ui_print "- Kernel compatible con ZRAM Multi-Comp (modo: LZ4 caliente + ZSTD frio)"
else
  ui_print "- Kernel sin Multi-Comp/ZSTD (modo seguro: mem_limit + compactacion suave)"
fi

if [ -r /proc/pressure/memory ]; then
  ui_print "- PSI de memoria: disponible"
else
  ui_print "- PSI de memoria: no disponible (control por umbral de ZRAM)"
fi

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/bin/lux" 0 0 0755
set_perm "$MODPATH/bin/zram-ctl" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755

ui_print "- Instalacion completa. Reinicia para activar ZRAM Lux."
