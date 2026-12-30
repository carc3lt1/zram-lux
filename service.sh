#!/system/bin/sh

_ZDIR="${0%/*}"
chmod 0755 "$_ZDIR/bin/lux" "$_ZDIR/bin/zram-ctl" "$_ZDIR/bin/zram-cronos" "$_ZDIR/bin/zram-ia" "$_ZDIR/bin/zram-hw" "$_ZDIR/bin/zram-juegos" "$_ZDIR/bin/zram-reposo" 2>/dev/null
chmod 0644 "$_ZDIR/webroot/index.html" 2>/dev/null
export PATH=/system/bin:/vendor/bin:/data/adb/ksu/bin:/data/adb/ap/bin:$PATH

MOD=${0%/*}
ZRAM=/sys/block/zram0
DEV=/dev/block/zram0
PIDFILE="$MOD/gobernador.pid"
CFGFILE="$MOD/config.txt"

MODO_AHORA=0
[ "$1" = "--ahora" ] && MODO_AHORA=1

if [ "$MODO_AHORA" -eq 0 ]; then
  while [ "$(getprop sys.boot_completed)" != "1" ]; do
    sleep 2
  done
  sleep 5
else
  if [ -f "$PIDFILE" ]; then
    old_pid=$(cat "$PIDFILE" 2>/dev/null)
    if [ -n "$old_pid" ] && kill -0 "$old_pid" 2>/dev/null; then
      kill "$old_pid" 2>/dev/null
      sleep 1
    fi
    rm -f "$PIDFILE"
  fi
fi

[ -d "$ZRAM" ] || exit 0

# 1. Leer memoria fisica y calcular parametros dinamicos en MiB (seguro para mksh 32-bit)
mem_total_kb=0
mem_avail_kb=0
swap_total_kb=0
swap_free_kb=0
while read -r k v _; do
  case "$k" in
    MemTotal:)     mem_total_kb="$v" ;;
    MemAvailable:) mem_avail_kb="$v" ;;
    SwapTotal:)    swap_total_kb="$v" ;;
    SwapFree:)     swap_free_kb="$v" ;;
  esac
done < /proc/meminfo

[ "$mem_total_kb" -gt 0 ] || exit 0
mem_total_mb=$((mem_total_kb / 1024))

# disksize: 100% de la RAM hasta un tope de 12 GiB (12288 MiB)
disksize_mb="$mem_total_mb"
[ "$disksize_mb" -gt 12288 ] && disksize_mb=12288
[ "$disksize_mb" -lt 1024 ] && disksize_mb=1024

# mem_limit: ~35% de la RAM fisica, acotado entre 768 MiB y 4096 MiB
memlimit_mb=$((mem_total_mb * 35 / 100))
[ "$memlimit_mb" -lt 768 ] && memlimit_mb=768
[ "$memlimit_mb" -gt 4096 ] && memlimit_mb=4096

# umbral del gobernador: ~1/15 del mem_limit, entre 128 y 384 MiB
umbral_mb=$((memlimit_mb / 15))
[ "$umbral_mb" -lt 128 ] && umbral_mb=128
[ "$umbral_mb" -gt 384 ] && umbral_mb=384

# 2. Detectar algoritmos disponibles
algos=$(cat "$ZRAM/comp_algorithm" 2>/dev/null)
hot_algo=""
for a in lz4 lzo-rle lzo; do
  case " $algos " in
    *" $a "*|*" [$a] "*) hot_algo="$a"; break ;;
  esac
done

has_zstd=0
case " $algos " in
  *" zstd "*|*" [zstd] "*) has_zstd=1 ;;
esac

has_multi=0
[ -w "$ZRAM/recomp_algorithm" ] && [ -w "$ZRAM/recompress" ] && [ "$has_zstd" -eq 1 ] && has_multi=1

# 3. Configurar zram0 si necesita activar multi-comp o ajustar disksize
configurar_zram() {
  ya_configurado=0
  if [ "$has_multi" -eq 1 ]; then
    grep -q "zstd" "$ZRAM/recomp_algorithm" 2>/dev/null && ya_configurado=1
  else
    ya_configurado=1
  fi

  if [ "$ya_configurado" -eq 1 ]; then
    [ -w "$ZRAM/mem_limit" ] && echo "${memlimit_mb}M" > "$ZRAM/mem_limit" 2>/dev/null
    return 0
  fi

  # Guardia anti-OOM proporcional (12.5% RAM, minimo 512 MiB, maximo 1.5 GiB)
  margen_kb=$((mem_total_kb / 8))
  [ "$margen_kb" -lt 524288 ] && margen_kb=524288
  [ "$margen_kb" -gt 1572864 ] && margen_kb=1572864

  swap_used_kb=$((swap_total_kb - swap_free_kb))
  need_kb=$((swap_used_kb + margen_kb))

  if [ "$mem_avail_kb" -lt "$need_kb" ]; then
    [ -w "$ZRAM/mem_limit" ] && echo "${memlimit_mb}M" > "$ZRAM/mem_limit" 2>/dev/null
    return 0
  fi

  if grep -q "$DEV" /proc/swaps 2>/dev/null; then
    swapoff "$DEV" || return 1
  fi

  ok=0
  for _ in 1 2 3 4 5; do
    if echo 1 > "$ZRAM/reset" 2>/dev/null; then
      ok=1
      break
    fi
    sleep 1
  done
  [ "$ok" -eq 1 ] || return 1

  [ -n "$hot_algo" ] && echo "$hot_algo" > "$ZRAM/comp_algorithm" 2>/dev/null

  if [ "$has_multi" -eq 1 ]; then
    echo "algo=zstd priority=1" > "$ZRAM/recomp_algorithm" 2>/dev/null \
      || echo "algo=zstd" > "$ZRAM/recomp_algorithm" 2>/dev/null
  fi

  echo "${disksize_mb}M" > "$ZRAM/disksize" 2>/dev/null
  [ -w "$ZRAM/mem_limit" ] && echo "${memlimit_mb}M" > "$ZRAM/mem_limit" 2>/dev/null

  mkswap "$DEV" >/dev/null 2>&1
  swapon -p 10 "$DEV" 2>/dev/null || swapon "$DEV"
}

configurar_zram

# 4. Sondear capacidades efectivas post-configuracion y generar config.txt para el gobernador
modo_tiered=0
recomp_threshold=0
if [ -w "$ZRAM/idle" ] && [ -w "$ZRAM/recompress" ] && grep -q "zstd" "$ZRAM/recomp_algorithm" 2>/dev/null; then
  if echo "type=idle threshold=1024" > "$ZRAM/recompress" 2>/dev/null; then
    modo_tiered=1
    recomp_threshold=1
  elif echo "type=idle" > "$ZRAM/recompress" 2>/dev/null; then
    modo_tiered=1
    recomp_threshold=0
  fi
fi

usar_psi=0
[ -r /proc/pressure/memory ] && usar_psi=1

cat << CFGEOF > "$CFGFILE"
ram_mb=$mem_total_mb
disksize_mb=$disksize_mb
memlimit_mb=$memlimit_mb
umbral_mb=$umbral_mb
modo_tiered=$modo_tiered
recomp_threshold=$recomp_threshold
usar_psi=$usar_psi
CFGEOF

# 5. Arrancar gobernador Lux/WASM (instancia unica, baja prioridad)
# Token de sesion exclusivo para root (autentica LuxNet local)
if [ ! -s "$MOD/token" ]; then
  if [ -r /proc/sys/kernel/random/uuid ]; then
    tr -d "-" < /proc/sys/kernel/random/uuid > "$MOD/token"
  else
    printf "%s%s
" "$$" "$(date +%s)" > "$MOD/token"
  fi
  chmod 0600 "$MOD/token"
fi
rm -f "$MOD/luxnet.addr" "$MOD/cmd.req"

detectar_soc() {
  local SOC_CFG="$MOD/soc_config.txt"
  local cpu_uclamp=0
  local top_min_orig="0.00" top_max_orig="max" top_lat_orig="1" bg_max_orig="57.00"

  local STOCK_F="/dev/.zram_lux_stock"
  if [ -w /dev/cpuctl/top-app/cpu.uclamp.min ] && [ -w /dev/cpuctl/background/cpu.uclamp.max ]; then
    cpu_uclamp=1
    if [ -r "$STOCK_F" ]; then
      . "$STOCK_F"
    else
      v=$(cat /dev/cpuctl/top-app/cpu.uclamp.min 2>/dev/null); [ -n "$v" ] && top_min_orig="$v"
      v=$(cat /dev/cpuctl/top-app/cpu.uclamp.max 2>/dev/null); [ -n "$v" ] && top_max_orig="$v"
      v=$(cat /dev/cpuctl/top-app/cpu.uclamp.latency_sensitive 2>/dev/null); [ -n "$v" ] && top_lat_orig="$v"
      v=$(cat /dev/cpuctl/background/cpu.uclamp.max 2>/dev/null); [ -n "$v" ] && bg_max_orig="$v"
      printf 'top_min_orig=%s\ntop_max_orig=%s\ntop_lat_orig=%s\nbg_max_orig=%s\n' \
        "$top_min_orig" "$top_max_orig" "$top_lat_orig" "$bg_max_orig" > "$STOCK_F"
    fi
  fi

  local cpu_p0="" cpu_p1="" cpu_p2="" cpu_max_mhz=0 idx=0
  for p in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -r "$p/scaling_cur_freq" ] || continue
    real_p=$(readlink -f "$p/scaling_cur_freq" 2>/dev/null || echo "$p/scaling_cur_freq")
    case "$idx" in
      0) cpu_p0="$real_p" ;;
      1) cpu_p1="$real_p" ;;
      2) cpu_p2="$real_p" ;;
    esac
    mf=$(cat "$p/cpuinfo_max_freq" 2>/dev/null)
    [ -z "$mf" ] && mf=$(cat "$p/scaling_max_freq" 2>/dev/null)
    case "$mf" in
      ''|*[!0-9]*) ;;
      *)
        mf_m=$((mf / 1000))
        [ "$mf_m" -gt "$cpu_max_mhz" ] && cpu_max_mhz=$mf_m
        ;;
    esac
    idx=$((idx + 1))
  done
  [ "$cpu_max_mhz" -le 0 ] && cpu_max_mhz=2600

  # Elige la frecuencia real exacta mas cercana al porcentaje objetivo en una tabla ordenada
  elegir_freq_pct() {
    local lista="$1" pct="$2"
    set -- $lista
    local n=$#
    [ "$n" -eq 0 ] && { echo 0; return; }
    local pos=$(( (n - 1) * pct / 100 + 1 ))
    [ "$pos" -lt 1 ] && pos=1
    [ "$pos" -gt "$n" ] && pos=$n
    eval "echo \${$pos}"
  }

  local gpu_backend="none" gpu_dir="" gpu_max_opp=0
  local gpu_fmin=0 gpu_f35=0 gpu_f50=0 gpu_f60=0 gpu_f75=0 gpu_fmax=0
  local freqs=""

  if [ -w /sys/kernel/ged/hal/custom_upbound_gpu_freq ] && [ -w /sys/kernel/ged/hal/custom_boost_gpu_freq ]; then
    gpu_backend="ged"
    gpu_dir="/sys/kernel/ged/hal"
    cnt=$(cat /sys/kernel/ged/hal/total_gpu_freq_level_count 2>/dev/null)
    if [ -n "$cnt" ] && [ "$cnt" -gt 1 ] 2>/dev/null; then
      gpu_max_opp=$((cnt - 1))
    fi
  elif [ -w /sys/class/kgsl/kgsl-3d0/devfreq/max_freq ]; then
    gpu_backend="kgsl"
    gpu_dir=$(readlink -f /sys/class/kgsl/kgsl-3d0 2>/dev/null || echo "/sys/class/kgsl/kgsl-3d0")
    raw_f=$(cat "$gpu_dir/devfreq/available_frequencies" "$gpu_dir/gpu_available_frequencies" 2>/dev/null | tr ' ' '\n' | grep -E '^[0-9]+$' | sort -nu)
    freqs=$(echo "$raw_f" | tr '\n' ' ')
  else
    for d in /sys/class/devfreq/*gpu* /sys/class/devfreq/*mali*; do
      if [ -w "$d/max_freq" ] && [ -r "$d/cur_freq" ]; then
        gpu_backend="devfreq"
        gpu_dir=$(readlink -f "$d" 2>/dev/null || echo "$d")
        raw_f=$(cat "$gpu_dir/available_frequencies" 2>/dev/null | tr ' ' '\n' | grep -E '^[0-9]+$' | sort -nu)
        freqs=$(echo "$raw_f" | tr '\n' ' ')
        break
      fi
    done
  fi

  if [ -n "$freqs" ]; then
    gpu_fmin=$(elegir_freq_pct "$freqs" 0)
    gpu_f35=$(elegir_freq_pct "$freqs" 35)
    gpu_f50=$(elegir_freq_pct "$freqs" 50)
    gpu_f60=$(elegir_freq_pct "$freqs" 60)
    gpu_f75=$(elegir_freq_pct "$freqs" 75)
    gpu_fmax=$(elegir_freq_pct "$freqs" 100)
  elif [ "$gpu_backend" = "kgsl" ] || [ "$gpu_backend" = "devfreq" ]; then
    sub="$gpu_dir"
    [ "$gpu_backend" = "kgsl" ] && sub="$gpu_dir/devfreq"
    gpu_fmin=$(cat "$sub/min_freq" 2>/dev/null || echo 0)
    gpu_fmax=$(cat "$sub/max_freq" 2>/dev/null || echo 0)
    gpu_f35="$gpu_fmin"; gpu_f50="$gpu_fmax"; gpu_f60="$gpu_fmax"; gpu_f75="$gpu_fmax"
  fi

  local therm_soc="" therm_gpu="" therm_batt="" batt_exacto=0
  for z in /sys/class/thermal/thermal_zone*; do
    [ -r "$z/type" ] && [ -r "$z/temp" ] || continue
    t=""
    read -r t < "$z/type" 2>/dev/null || continue
    rol=""
    case "$t" in
      soc_max|soc-max|cpu-0-0|cpu-0-0-usr|tsens_tz_sensor0)
        [ -z "$therm_soc" ] && rol="soc" ;;
      *cpu*)
        [ -z "$therm_soc" ] && rol="soc" ;;
      gpu0|gpu-0|gpuss-0|gpuss-0-usr|*gpu*)
        [ -z "$therm_gpu" ] && rol="gpu" ;;
      battery)
        rol="batt_exacto" ;;
      batt|bms)
        [ "$batt_exacto" -eq 0 ] && [ -z "$therm_batt" ] && rol="batt" ;;
    esac
    [ -z "$rol" ] && continue

    v=""
    read -r v < "$z/temp" 2>/dev/null || continue
    case "$v" in ''|*[!0-9]*) continue ;; esac
    if [ "$v" -lt 10 ] || [ "$v" -gt 115000 ]; then
      continue
    fi
    real_z=$(readlink -f "$z/temp" 2>/dev/null || echo "$z/temp")
    case "$rol" in
      soc) therm_soc="$real_z" ;;
      gpu) therm_gpu="$real_z" ;;
      batt_exacto) therm_batt="$real_z"; batt_exacto=1 ;;
      batt) therm_batt="$real_z" ;;
    esac
    [ -n "$therm_soc" ] && [ -n "$therm_gpu" ] && [ "$batt_exacto" -eq 1 ] && break
  done

  if [ -z "$therm_batt" ] && [ -r /sys/class/power_supply/battery/temp ]; then
    therm_batt=$(readlink -f /sys/class/power_supply/battery/temp 2>/dev/null || echo "/sys/class/power_supply/battery/temp")
  fi

  local ruta_brillo=""
  for bf in /sys/class/backlight/*/brightness /sys/class/leds/*backlight*/brightness /sys/devices/platform/*/backlight/*/brightness; do
    if [ -r "$bf" ]; then
      real_bf=$(readlink -f "$bf" 2>/dev/null || echo "$bf")
      case "$real_bf" in
        /sys/devices/*|/sys/kernel/*)
          ruta_brillo="$real_bf"
          break ;;
      esac
    fi
  done

  # Motor de memoria v1.5.0: DRAM devfreq universal + VM cache + read_ahead_kb (/data)
  local MEM_STOCK="/dev/.zram_lux_mem_stock"
  local dram_dir="" dram_min_orig="" dram_f50="" dram_div=1000000
  local vm_swap_orig="" vm_vfs_orig=""
  local ra_ruta="" ra_orig="" ra_juegos=""

  for dfd in /sys/class/devfreq/*; do
    [ -d "$dfd" ] || continue
    bn=$(basename "$dfd")
    case "$bn" in
      *gpu*|*kgsl*|*mali*|*adreno*) continue ;;
      *dvfsrc*|*ddr*|*dram*|*mif*|*llcc*) ;;
      *) continue ;;
    esac
    real_d=$(readlink -f "$dfd" 2>/dev/null)
    case "$real_d" in /sys/devices/*) ;; *) continue ;; esac
    if [ -w "$real_d/min_freq" ] && [ -r "$real_d/cur_freq" ] && [ -r "$real_d/available_frequencies" ]; then
      dram_dir="$real_d"
      break
    fi
  done

  if [ -n "$dram_dir" ]; then
    local max_len=0
    for f in $(cat "$dram_dir/available_frequencies" 2>/dev/null); do
      case "$f" in ''|*[!0-9]*) continue ;; esac
      [ "${#f}" -gt "$max_len" ] && max_len="${#f}"
    done
    if [ "$max_len" -ge 8 ]; then
      dram_div=1000000
    elif [ "$max_len" -ge 5 ]; then
      dram_div=1000
    else
      dram_div=1
    fi

    # Aritmetica segura para enteros de 32 bits en Android mksh
    local dmax_s=0
    for f in $(cat "$dram_dir/available_frequencies" 2>/dev/null); do
      case "$f" in ''|*[!0-9]*) continue ;; esac
      if [ "$dram_div" -eq 1000000 ]; then
        [ "${#f}" -gt 6 ] && fs="${f%??????}" || fs=0
      elif [ "$dram_div" -eq 1000 ]; then
        [ "${#f}" -gt 3 ] && fs="${f%???}" || fs=0
      else
        fs="$f"
      fi
      [ "$fs" -gt "$dmax_s" ] && dmax_s="$fs"
    done

    local dram_gov=$(cat "$dram_dir/governor" 2>/dev/null)
    [ "$dram_gov" = "userspace" ] && dmax_s=0

    if [ "$dmax_s" -gt 0 ]; then
      local target_s=$(( (dmax_s * 45) / 100 ))
      local best_s=0
      for f in $(cat "$dram_dir/available_frequencies" 2>/dev/null); do
        case "$f" in ''|*[!0-9]*) continue ;; esac
        if [ "$dram_div" -eq 1000000 ]; then
          [ "${#f}" -gt 6 ] && fs="${f%??????}" || fs=0
        elif [ "$dram_div" -eq 1000 ]; then
          [ "${#f}" -gt 3 ] && fs="${f%???}" || fs=0
        else
          fs="$f"
        fi
        if [ "$fs" -ge "$target_s" ] && [ "$fs" -lt "$dmax_s" ]; then
          if [ "$best_s" -eq 0 ] || [ "$fs" -lt "$best_s" ]; then
            best_s="$fs"
            dram_f50="$f"
          fi
        fi
      done
    fi
  fi

  # Detectar read_ahead_kb real del volumen /data
  set -- $(df /data 2>/dev/null | tail -n 1)
  if [ -n "$1" ]; then
    local data_real=$(readlink -f "$1" 2>/dev/null || echo "$1")
    local data_bn=$(basename "$data_real")
    if [ -w "/sys/block/$data_bn/queue/read_ahead_kb" ]; then
      local real_ra=$(readlink -f "/sys/block/$data_bn/queue/read_ahead_kb" 2>/dev/null)
      case "$real_ra" in /sys/devices/*) ra_ruta="$real_ra" ;; esac
    fi
  fi

  # Respaldo stock unico por arranque (no pisa valores originales al recargar en caliente)
  if [ -r "$MEM_STOCK" ]; then
    . "$MEM_STOCK"
  else
    [ -n "$dram_dir" ] && dram_min_orig=$(cat "$dram_dir/min_freq" 2>/dev/null)
    [ -w /proc/sys/vm/swappiness ] && vm_swap_orig=$(cat /proc/sys/vm/swappiness 2>/dev/null)
    [ -w /proc/sys/vm/vfs_cache_pressure ] && vm_vfs_orig=$(cat /proc/sys/vm/vfs_cache_pressure 2>/dev/null)
    [ -n "$ra_ruta" ] && ra_orig=$(cat "$ra_ruta" 2>/dev/null)
    cat << MEMEOF > "$MEM_STOCK"
dram_dir=$dram_dir
dram_min_orig=$dram_min_orig
vm_swap_orig=$vm_swap_orig
vm_vfs_orig=$vm_vfs_orig
ra_ruta=$ra_ruta
ra_orig=$ra_orig
MEMEOF
  fi

  case "$ra_orig" in
    ''|*[!0-9]*) ra_juegos="" ;;
    *) [ "$ra_orig" -gt 0 ] && [ "$ra_orig" -lt 1024 ] && ra_juegos=1024 ;;
  esac

  # Motor de red baja latencia + pausa termica de carga v1.7.0
  local NET_STOCK="/dev/.zram_lux_net_stock"
  local net_cc_orig="" net_cc_juegos="" net_ll_orig="" net_nsl_orig=""

  if [ -r /proc/sys/net/ipv4/tcp_available_congestion_control ]; then
    case " $(cat /proc/sys/net/ipv4/tcp_available_congestion_control 2>/dev/null) " in
      *" bbr "*) net_cc_juegos="bbr" ;;
    esac
  fi

  local BAT_DIR="/sys/class/power_supply/battery"

  if [ -r "$NET_STOCK" ]; then
    . "$NET_STOCK"
  else
    [ -w /proc/sys/net/ipv4/tcp_congestion_control ] && net_cc_orig=$(cat /proc/sys/net/ipv4/tcp_congestion_control 2>/dev/null)
    [ -w /proc/sys/net/ipv4/tcp_low_latency ] && net_ll_orig=$(cat /proc/sys/net/ipv4/tcp_low_latency 2>/dev/null)
    [ -w /proc/sys/net/ipv4/tcp_notsent_lowat ] && net_nsl_orig=$(cat /proc/sys/net/ipv4/tcp_notsent_lowat 2>/dev/null)
    cat << NETEOF > "$NET_STOCK"
net_cc_orig=$net_cc_orig
net_ll_orig=$net_ll_orig
net_nsl_orig=$net_nsl_orig
NETEOF
  fi

  cat << SOCEOF > "$SOC_CFG"
cpu_uclamp=$cpu_uclamp
top_min_orig=$top_min_orig
top_max_orig=$top_max_orig
top_lat_orig=$top_lat_orig
bg_max_orig=$bg_max_orig
cpu_p0=$cpu_p0
cpu_p1=$cpu_p1
cpu_p2=$cpu_p2
cpu_max_mhz=$cpu_max_mhz
gpu_backend=$gpu_backend
gpu_dir=$gpu_dir
gpu_max_opp=$gpu_max_opp
gpu_fmin=$gpu_fmin
gpu_f35=$gpu_f35
gpu_f50=$gpu_f50
gpu_f60=$gpu_f60
gpu_f75=$gpu_f75
gpu_fmax=$gpu_fmax
therm_soc=$therm_soc
therm_gpu=$therm_gpu
therm_batt=$therm_batt
ruta_brillo=$ruta_brillo
dram_dir=$dram_dir
dram_min_orig=$dram_min_orig
dram_f50=$dram_f50
dram_div=$dram_div
vm_swap_orig=$vm_swap_orig
vm_vfs_orig=$vm_vfs_orig
ra_ruta=$ra_ruta
ra_orig=$ra_orig
ra_juegos=$ra_juegos
net_cc_orig=$net_cc_orig
net_cc_juegos=$net_cc_juegos
net_ll_orig=$net_ll_orig
net_nsl_orig=$net_nsl_orig
SOCEOF
}

iniciar_gobernador() {
  detectar_soc
  [ -x "$MOD/bin/lux" ] || return 0
  GOB_BIN="$MOD/zram_gobernador.lxz"
  [ -f "$GOB_BIN" ] || GOB_BIN="$MOD/zram_gobernador.wasm"
  [ -f "$GOB_BIN" ] || return 0

  if [ -f "$PIDFILE" ]; then
    old_pid=$(cat "$PIDFILE" 2>/dev/null)
    if [ -n "$old_pid" ] && kill -0 "$old_pid" 2>/dev/null; then
      return 0
    fi
  fi

  nohup nice -n 19 "$MOD/bin/lux" ejecutar \
    --max-pasos 999999999999999999 \
    "$GOB_BIN" \
    </dev/null >/dev/null 2>"$MOD/gobernador.err" &
  echo "$!" > "$PIDFILE"
}

iniciar_gobernador

pantalla_apagada_sh() {
  local _br_ruta="" _k="" _v="" _cand="" _bv=""
  if [ -r "$MOD/soc_config.txt" ]; then
    while IFS='=' read -r _k _v; do
      case "$_k" in
        brillo_ruta|ruta_brillo|backlight_ruta|brillo)
          [ -r "$_v" ] && _br_ruta="$_v" && break
          ;;
      esac
    done < "$MOD/soc_config.txt"
  fi
  if [ -z "$_br_ruta" ]; then
    for _cand in /sys/class/backlight/*/brightness /sys/class/leds/lcd-backlight/brightness; do
      if [ -r "$_cand" ]; then
        _br_ruta="$_cand"
        break
      fi
    done
  fi
  if [ -n "$_br_ruta" ] && [ -r "$_br_ruta" ]; then
    IFS= read -r _bv < "$_br_ruta" 2>/dev/null || return 1
    [ "$_bv" = "0" ] && return 0
  fi
  return 1
}

iniciar_vigilante_ia() {
  local wp="$MOD/ia_watcher.pid"
  if [ -f "$wp" ]; then
    local oldp
    read -r oldp < "$wp"
    [ -n "$oldp" ] && kill "$oldp" 2>/dev/null
  fi
  (
    while [ -d "$MOD" ]; do
      if [ -s "$MOD/ia.key" ] && [ -s "$MOD/ia_auto.txt" ]; then
        IFS= read -r _ia_on < "$MOD/ia_auto.txt"
        case "$_ia_on" in
          1*)
            _int_min=45
            if [ -s "$MOD/ia_intervalo_min.txt" ]; then
              IFS= read -r _iv < "$MOD/ia_intervalo_min.txt"
              case "$_iv" in
                ''|*[!0-9]*) ;;
                *)
                  [ "$_iv" -lt 1 ] && _iv=1
                  [ "$_iv" -gt 180 ] && _iv=180
                  _int_min="$_iv"
                  ;;
              esac
            fi
            _pant_off=0
            _eff_min="$_int_min"
            if pantalla_apagada_sh; then
              _pant_off=1
              [ "$_eff_min" -lt 60 ] && _eff_min=60
            fi
            _now_s=$(date +%s 2>/dev/null || echo 0)
            _last_s=0
            [ -s "$MOD/.ia_ultimo_ts" ] && IFS= read -r _last_s < "$MOD/.ia_ultimo_ts"
            case "$_last_s" in ''|*[!0-9]*) _last_s=0 ;; esac
            _esp_s=$((_eff_min * 60 - 5))
            if [ -f "$MOD/bin/zram-ia" ] && { { [ "$_pant_off" -eq 0 ] && [ -f "$MOD/ia_pendiente.flag" ]; } || [ $((_now_s - _last_s)) -ge "$_esp_s" ]; }; then
              _ia_res=$(sh "$MOD/bin/zram-ia" auto 2>/dev/null || true)
              case "$_ia_res" in
                *bateria_baja*|*tope_diario*)
                  sleep 180
                  continue
                  ;;
                *en_juego*)
                  sleep 120
                  continue
                  ;;
              esac
            fi
            if [ "$_pant_off" -eq 1 ]; then
              sleep 60
            elif [ "$_int_min" -le 5 ]; then
              sleep 20
            else
              sleep 60
            fi
            continue
            ;;
        esac
      fi
      sleep 120
    done
  ) </dev/null >/dev/null 2>&1 &
  echo "$!" > "$wp"
}

iniciar_vigilante_ia

matar_arbol_pid() {
  local root_pid="$1" p="" st=""
  [ -n "$root_pid" ] || return 0
  for p in /proc/[0-9]*; do
    [ -r "$p/stat" ] || continue
    IFS= read -r st < "$p/stat" 2>/dev/null || continue
    st="${st##*) }"
    set -- $st
    if [ "$2" = "$root_pid" ]; then
      kill "${p#/proc/}" 2>/dev/null || true
    fi
  done
  kill "$root_pid" 2>/dev/null || true
}

construir_cache_juegos() {
  local tmp="$MOD/.juegos_cache.tmp"
  local cache="$MOD/juegos_cache.txt"
  local line="" p="" pkg=""
  : > "$tmp"

  if command -v dumpsys >/dev/null 2>&1; then
    dumpsys game 2>/dev/null | tr -d '\r' | while IFS= read -r line; do
      p=""
      case "$line" in
        *"No intervention found for package "*)
          p="${line#*No intervention found for package }"
          p="${p%% *}"
          ;;
        *"[Name:"*)
          p="${line#*\[Name:}"
          p="${p%% *}"
          p="${p%%]*}"
          ;;
      esac
      case "$p" in
        *.*) printf '%s\n' "$p" ;;
      esac
    done >> "$tmp"

    if [ ! -s "$tmp" ]; then
      dumpsys package packages 2>/dev/null | grep -E 'Package \[|(appC|c)ategory=0([^0-9]|$)|IS_GAME' | while IFS= read -r line; do
        case "$line" in
          *"Package ["*)
            pkg="${line#*Package [}"
            pkg="${pkg%%]*}"
            ;;
          *category=0*|*Category=0*|*IS_GAME*)
            [ -n "$pkg" ] && printf '%s\n' "$pkg" && pkg=""
            ;;
        esac
      done >> "$tmp"
    fi
  fi

  sort -u "$tmp" > "$MOD/juegos_auto.txt"
  if [ -s "$MOD/juegos_extra.txt" ]; then
    tr -d '\r \t' < "$MOD/juegos_extra.txt" | sed 's/#.*//; /^$/d' >> "$tmp"
  fi

  sort -u "$tmp" > "$cache"
  rm -f "$MOD/juegos_lista.json"
  rm -f "$tmp"
}

iniciar_vigilante_juegos() {
  local wp="$MOD/juegos_watcher.pid"
  local out="$MOD/juego_activo.txt"
  local cache="$MOD/juegos_cache.txt"
  local extra="$MOD/juegos_extra.txt"

  if [ -f "$wp" ]; then
    local oldp=""
    IFS= read -r oldp < "$wp"
    matar_arbol_pid "$oldp"
    rm -f "$wp"
  fi
  rm -f "$out" "${out}.tmp"

  command -v logcat >/dev/null 2>&1 || return 0
  construir_cache_juegos
  [ -s "$cache" ] || return 0

  (
    escribir_estado_juego() {
      printf '%s\n' "$1" > "${out}.tmp" && mv -f "${out}.tmp" "$out"
    }

    cargar_juegos_ram() {
      JUEGOS="|"
      local _jp=""
      if [ -s "$cache" ]; then
        while IFS= read -r _jp; do
          [ -n "$_jp" ] && JUEGOS="${JUEGOS}${_jp}|"
        done < "$cache"
      fi
    }

    trap 'rm -f "$out" "${out}.tmp"; exit 0' TERM INT EXIT

    fallos=0
    primera=1
    while [ -d "$MOD" ]; do
      t0=$(date +%s 2>/dev/null || echo 0)
      if [ "$primera" -eq 1 ] && [ -s "$cache" ]; then
        primera=0
      else
        construir_cache_juegos
      fi
      cargar_juegos_ram
      if [ "$JUEGOS" = "|" ]; then
        rm -f "$out" "${out}.tmp"
        sleep 120
        continue
      fi

      escribir_estado_juego "0|"
      logcat -b events -T 1 -s \
        wm_set_resumed_activity:I \
        wm_resumed_activity:I \
        am_focused_activity:I \
        am_resume_activity:I 2>/dev/null | (
        prev_est="0"
        prev_pkg=""
        while IFS= read -r line; do
          case "$line" in
            */*) ;;
            *) continue ;;
          esac
          left="${line%%/*}"
          pkg="${left##*,}"
          pkg="${pkg##*[}"
          case "$pkg" in
            *.*) ;;
            *) continue ;;
          esac
          case "$pkg" in
            *[!a-zA-Z0-9._-]*) continue ;;
          esac

          if [ -f "$MOD/.juegos_dirty" ] || [ /data/system/packages.xml -nt "$cache" ] 2>/dev/null ert{}ert{} [ "$extra" -nt "$cache" ] 2>/dev/null; then
            rm -f "$MOD/.juegos_dirty"
            construir_cache_juegos
            cargar_juegos_ram
          fi

          case "$JUEGOS" in
            *"|$pkg|"*) est="1" ;;
            *) est="0" ;;
          esac

          if [ "$est" = "1" ]; then
            if [ "$prev_est" != "1" ] || [ "$prev_pkg" != "$pkg" ]; then
              escribir_estado_juego "1|$pkg"
              prev_est="1"
              prev_pkg="$pkg"
            fi
          else
            if [ "$prev_est" != "0" ]; then
              escribir_estado_juego "0|"
              prev_est="0"
              prev_pkg=""
            fi
          fi
        done
      )

      rm -f "$out" "${out}.tmp"
      t1=$(date +%s 2>/dev/null || echo 0)
      if [ $((t1 - t0)) -lt 3 ]; then
        fallos=$((fallos + 1))
        [ "$fallos" -ge 3 ] && exit 0
        sleep 60
      else
        fallos=0
        sleep 5
      fi
    done
  ) </dev/null >/dev/null 2>&1 &
  echo "$!" > "$wp"
}

iniciar_vigilante_juegos

iniciar_vigilante_reposo() {
  local wp="$MOD/reposo_watcher.pid"
  if [ -f "$wp" ]; then
    local oldp
    read -r oldp < "$wp"
    [ -n "$oldp" ] && kill "$oldp" 2>/dev/null
  fi
  [ -f "$MOD/bin/zram-hw" ] && sh "$MOD/bin/zram-hw" refrescar >/dev/null 2>&1 &
  [ -f "$MOD/bin/zram-reposo" ] || return 0
  sh "$MOD/bin/zram-reposo" vigilar </dev/null >/dev/null 2>&1 &
  echo "$!" > "$wp"
}

iniciar_vigilante_reposo
