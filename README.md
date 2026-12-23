# ZRAM Lux (zram_lux)

Módulo universal para **KernelSU, KernelSU-Next, APatch y Magisk** (arm64-v8a) que evita el desbordamiento de ZRAM y optimiza la densidad de memoria sin matar aplicaciones en segundo plano.

Está gobernado por un demonio WebAssembly compilado con [Lux](https://github.com/carc3lt1/lux-carc) (~11 KiB .wasm, sandbox estricto por capacidades pide).

## Qué hace

1. **Cálculo dinámico según tu RAM (MemTotal):**
   - disksize: 100% de la RAM física (tope en 12 GiB).
   - mem_limit: techo duro al ~35% de la RAM física (entre 768 MiB y 4 GiB) para evitar que ZRAM canibalice el page cache.
2. **Doble capa LZ4 + ZSTD (kernels Linux 6.2+ con CONFIG_ZRAM_MULTI_COMP):**
   - **Capa caliente (lz4):** absorbe el swap inmediato con mínima latencia en la UI.
   - **Capa fría (zstd):** marca páginas con idle, espera 180 s y recomprime solo las que nadie volvió a tocar (recompress + compact).
3. **Degradación automática en kernels antiguos:**
   - Si tu kernel no incluye recomp_algorithm o zstd, aplica el techo mem_limit y compactación suave (modo=compact) sin romper nada.
4. **Freno por presión de memoria (PSI):**
   - Lee /proc/pressure/memory; si some avg10 >= 5.0, pospone el ciclo para no competir con juegos o apps pesadas.

## Requisitos

- Dispositivo **ARM64 (aarch64)** con **Android 14+ (API 34+)** y `/sys/block/zram0`.
- Root con **KernelSU**, **KernelSU-Next**, **APatch** o **Magisk**.
- No requiere flashear un kernel personalizado.

## Instalación

1. Descarga zram-lux-v1.0.0-arm64.zip desde **Releases**.
2. Instálalo desde tu gestor de root (KernelSU / KernelSU-Next / APatch / Magisk).
3. Reinicia el dispositivo.

## Verificación tras reiniciar

```sh
su -c '
  cat /data/adb/modules/zram_lux/config.txt
  cat /data/adb/modules/zram_lux/estado.txt
  cat /sys/block/zram0/recomp_algorithm 2>/dev/null
  cat /sys/block/zram0/mm_stat
'
```

## Compilar desde fuente

```bash
./scripts/empaquetar.sh
```
