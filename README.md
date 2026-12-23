# ZRAM Lux (zram_lux)

Módulo universal para **KernelSU, KernelSU-Next, APatch y Magisk** (arm64-v8a, Android 14+) que evita el desbordamiento de ZRAM y optimiza la densidad de memoria sin matar aplicaciones en segundo plano.

Está gobernado por un demonio WebAssembly compilado con [Lux](https://github.com/carc3lt1/lux-carc) bajo sandbox estricto de capacidades (pide), con **WebUI nativa** controlada en tiempo real mediante el protocolo interno **LuxNet (LXP)** y actualizaciones automáticas OTA (updateJson).

## Qué hace

1. **Cálculo dinámico según tu RAM (MemTotal):**
   - disksize: 100% de la RAM física (tope en 12 GiB).
   - mem_limit: techo duro al ~35% de la RAM física (entre 768 MiB y 4 GiB) para evitar que ZRAM canibalice el page cache.
2. **Doble capa LZ4 + ZSTD (kernels Linux 6.2+ con CONFIG_ZRAM_MULTI_COMP):**
   - **Capa caliente (lz4):** absorbe el swap inmediato con mínima latencia en la UI.
   - **Capa fría (zstd):** marca páginas con idle, espera el tiempo de enfriamiento del perfil y recomprime solo las que nadie volvió a tocar (recompress + compact).
3. **Degradación automática en kernels antiguos:**
   - Si tu kernel no incluye recomp_algorithm o zstd, aplica el techo mem_limit y compactación suave (modo=compact) sin romper nada.
4. **Freno por presión de memoria (PSI):**
   - Lee /proc/pressure/memory; si some avg10 supera el límite del perfil activo, pospone el ciclo para no competir con juegos o apps pesadas.
5. **WebUI nativa + protocolo LuxNet (LXP):**
   - El gobernador levanta un servidor **LuxNet** en un puerto efímero local (127.0.0.1) autenticado con un token root 0600 regenerado en cada arranque.
   - El panel webroot/index.html (100% offline) se comunica mediante zram_cli.wasm sin puertos expuestos a otras apps ni bloqueos de CORS.
6. **Instalador dual (Root nativo / Root temporal):**
   - Durante la instalación puedes elegir con las teclas de volumen entre activación al reiniciar (**Volumen +**) o activación inmediata en caliente sin reiniciar (**Volumen −**) para dispositivos con root temporal.

## Perfiles en caliente (sin reiniciar)

| Perfil | threshold | Enfriamiento | Freno PSI (avg10) | Enfoque |
| :--- | :---: | :---: | :---: | :--- |
| **Suave** | 2048 B | 300 s | 3.0 | Mínimo uso de CPU |
| **Equilibrado** | 1024 B | 180 s | 5.0 | Balance diario (por defecto) |
| **Agresivo** | 512 B | 90 s | 8.0 | Máxima densidad de RAM |

## Requisitos

- Dispositivo **ARM64 (aarch64)** con **Android 14+ (API 34+)** y /sys/block/zram0.
- Root con **KernelSU**, **KernelSU-Next**, **APatch** o **Magisk** (permanente o temporal).
- No requiere flashear un kernel personalizado.

## Instalación

1. Descarga zram-lux-v1.2.0-arm64.zip desde **Releases**.
2. Instálalo desde tu gestor de root (KernelSU / KernelSU-Next / APatch / Magisk).
3. Cuando el instalador pregunte (espera 15 s):
   - **Volumen +** *(por defecto)*: **Root nativo** — reinicia al terminar para activar el módulo.
   - **Volumen −**: **Root temporal** — se activa en caliente sin reiniciar (si reinicias y reactivas el root temporal, ejecuta su -c /data/local/tmp/zram-lux-activar.sh).
4. En **KernelSU / KernelSU-Next / APatch**, abre el botón **WebUI** en la tarjeta de **ZRAM Lux**.

> **Nota:** Si tu sistema tiene "Extensión de memoria" (swap en almacenamiento UFS), es recomendable dejarla en **Desactivado** para no desperdiciar espacio en disco mientras ZRAM Lux gestiona zram0.

## Control por terminal (LuxNet CLI)

```sh
su -c '/data/adb/modules/zram_lux/bin/zram-ctl estado'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl perfil agresivo'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl compactar'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl pausar'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl reanudar'
```

## Compilar desde fuente

```bash
./scripts/empaquetar.sh
```
