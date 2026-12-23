#!/system/bin/sh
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

iniciar_gobernador() {
  [ -x "$MOD/bin/lux" ] || return 0
  [ -f "$MOD/zram_gobernador.wasm" ] || return 0

  if [ -f "$PIDFILE" ]; then
    old_pid=$(cat "$PIDFILE" 2>/dev/null)
    if [ -n "$old_pid" ] && kill -0 "$old_pid" 2>/dev/null; then
      return 0
    fi
  fi

  nohup nice -n 19 "$MOD/bin/lux" ejecutar \
    --max-pasos 999999999999999999 \
    "$MOD/zram_gobernador.wasm" \
    </dev/null >/dev/null 2>"$MOD/gobernador.err" &
  echo "$!" > "$PIDFILE"
}

iniciar_gobernador
