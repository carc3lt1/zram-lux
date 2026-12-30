#!/system/bin/sh

# Restaurar prestart/preload de sistema si zram-reposo los desactivo
_RP_ORIG="$(dirname -- "$0")/reposo_prestart_orig.txt"
[ -r "$_RP_ORIG" ] || _RP_ORIG="/data/adb/modules/zram_lux/reposo_prestart_orig.txt"
if [ -s "$_RP_ORIG" ]; then
  while IFS='=' read -r _pk _pv; do
    [ -n "$_pk" ] && [ -n "$_pv" ] && setprop "$_pk" "$_pv" 2>/dev/null || true
  done < "$_RP_ORIG"
fi

MODDIR=${0%/*}
if [ -f "$MODDIR/gobernador.pid" ]; then
  PID=$(cat "$MODDIR/gobernador.pid" 2>/dev/null)
  [ -n "$PID" ] && kill "$PID" 2>/dev/null
fi
if [ -f "$MODDIR/ia_watcher.pid" ]; then
  IA_PID=$(cat "$MODDIR/ia_watcher.pid" 2>/dev/null)
  [ -n "$IA_PID" ] && kill "$IA_PID" 2>/dev/null
fi
rm -f "$MODDIR/gobernador.pid" "$MODDIR/ia_watcher.pid" "$MODDIR/ia_pendiente.flag" "$MODDIR/ia_ctx.json" "$MODDIR/estado.txt" "$MODDIR/gobernador.err" \
      "$MODDIR/config.txt" "$MODDIR/token" "$MODDIR/luxnet.addr" "$MODDIR/cmd.req" "$MODDIR/perfil.txt"
rm -f "$MODDIR/install_mode.txt" /data/local/tmp/zram-lux-activar.sh
rm -f "$MODDIR/soc_config.txt" "$MODDIR/soc_perfil.txt" "$MODDIR/cpu_on.txt" "$MODDIR/gpu_on.txt" "$MODDIR/install_mode.txt" /data/local/tmp/zram-lux-activar.sh
if [ -r /dev/.zram_lux_mem_stock ]; then
  . /dev/.zram_lux_mem_stock
  [ -n "$dram_dir" ] && [ -n "$dram_min_orig" ] && [ -w "$dram_dir/min_freq" ] && echo "$dram_min_orig" > "$dram_dir/min_freq" 2>/dev/null
  [ -n "$vm_swap_orig" ] && [ -w /proc/sys/vm/swappiness ] && echo "$vm_swap_orig" > /proc/sys/vm/swappiness 2>/dev/null
  [ -n "$vm_vfs_orig" ] && [ -w /proc/sys/vm/vfs_cache_pressure ] && echo "$vm_vfs_orig" > /proc/sys/vm/vfs_cache_pressure 2>/dev/null
  [ -n "$ra_ruta" ] && [ -n "$ra_orig" ] && [ -w "$ra_ruta" ] && echo "$ra_orig" > "$ra_ruta" 2>/dev/null
  rm -f /dev/.zram_lux_mem_stock
fi
if [ -r /dev/.zram_lux_net_stock ]; then
  . /dev/.zram_lux_net_stock
  [ -n "$net_cc_orig" ] && [ -w /proc/sys/net/ipv4/tcp_congestion_control ] && echo "$net_cc_orig" > /proc/sys/net/ipv4/tcp_congestion_control 2>/dev/null
  [ -n "$net_ll_orig" ] && [ -w /proc/sys/net/ipv4/tcp_low_latency ] && echo "$net_ll_orig" > /proc/sys/net/ipv4/tcp_low_latency 2>/dev/null
  [ -n "$net_nsl_orig" ] && [ -w /proc/sys/net/ipv4/tcp_notsent_lowat ] && echo "$net_nsl_orig" > /proc/sys/net/ipv4/tcp_notsent_lowat 2>/dev/null
  rm -f /dev/.zram_lux_net_stock
fi
