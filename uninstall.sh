#!/system/bin/sh
MODDIR=${0%/*}
if [ -f "$MODDIR/gobernador.pid" ]; then
  PID=$(cat "$MODDIR/gobernador.pid" 2>/dev/null)
  [ -n "$PID" ] && kill "$PID" 2>/dev/null
fi
rm -f "$MODDIR/gobernador.pid" "$MODDIR/estado.txt" "$MODDIR/gobernador.err" \
      "$MODDIR/config.txt" "$MODDIR/token" "$MODDIR/luxnet.addr" "$MODDIR/cmd.req" "$MODDIR/perfil.txt"
rm -f "$MODDIR/install_mode.txt" /data/local/tmp/zram-lux-activar.sh
rm -f "$MODDIR/soc_config.txt" "$MODDIR/soc_perfil.txt" "$MODDIR/cpu_on.txt" "$MODDIR/gpu_on.txt" "$MODDIR/install_mode.txt" /data/local/tmp/zram-lux-activar.sh
