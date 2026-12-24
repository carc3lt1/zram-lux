# ZRAM Lux (`zram_lux`)

Módulo universal para **KernelSU, KernelSU-Next, APatch, Magisk y root temporal puro** (`arm64-v8a`, Android 14+) que unifica gestión adaptativa de **ZRAM (`LZ4 + ZSTD`)**, gobernador **CPU EAS (`uclamp`)**, control de **GPU multi-SoC** y **motor de memoria DRAM/VM** en un solo demonio WebAssembly.

Está compilado con [Lux](https://github.com/carc3lt1/lux-carc) bajo sandbox estricto de capacidades (`pide`), con **WebUI nativa 100% offline** controlada en tiempo real mediante **LuxNet (LXP)** y actualizaciones automáticas OTA (`updateJson`).

## Capturas de la WebUI

| Pestaña ZRAM | Pestaña CPU / GPU |
| :---: | :---: |
| <img src="assets/webui-zram.jpg" width="280" alt="ZRAM Lux WebUI - Pestaña ZRAM"> | <img src="assets/webui-cpu-gpu.jpg" width="280" alt="ZRAM Lux WebUI - Pestaña CPU y GPU"> |

## Qué incluye

1. **ZRAM adaptativo coordinado con el contexto (`LZ4 + ZSTD` + PSI):**
   - Calcula `disksize` (100% de la RAM física, tope 12 GiB) y `mem_limit` (~35% de la RAM, entre 768 MiB y 4 GiB) según `MemTotal`.
   - En kernels Linux 6.2+ con `CONFIG_ZRAM_MULTI_COMP`, absorbe swap caliente con `lz4` y recomprime páginas inactivas con `zstd` (`recompress + compact`) cuando `PSI avg10` está bajo el límite; en kernels sin `zstd` degrada a `modo=compact`.
   - **Coordinación con Juegos y Reposo:** congela automáticamente recompresiones y compactaciones durante **Juegos** para evitar micro-tirones y adelanta la limpieza pendiente al apagar la pantalla (**Reposo**).
2. **Motor de memoria universal (DRAM + Caché VM + `read_ahead_kb`):**
   - **Bus DRAM (`devfreq`):** detecta `dvfsrc` (MediaTek), `llcc`/`ddr` (Snapdragon) o `mif` (Exynos/Tensor) y aplica un piso moderado (~45% del máximo real) únicamente en **Juegos** con **Térmico N0**, liberándolo de inmediato al subir temperatura o salir del juego.
   - **Caché de shaders y texturas (`/proc/sys/vm`):** reduce `swappiness` a `40` y `vfs_cache_pressure` a `35` durante **Juegos** para retener texturas y caché gráfico en RAM, restaurando los valores stock exactos al volver a uso diario.
   - **Lectura anticipada inteligente:** eleva `read_ahead_kb` de `/data` a `1024 KB` en **Juegos** solo si el valor stock es menor (respeta equipos con valores superiores).
3. **Modo `Auto` inteligente + `Reposo` por pantalla apagada (cero procesos externos):**
   - Sin `dumpsys` ni procesos externos: cruza carga/frecuencia GPU con la frecuencia pico de CPU para detectar tanto juegos exigentes como títulos en calidad gráfica baja, sin falsos positivos en escritorio o video.
   - Al detectar pantalla apagada (`brightness == 0` por ~9 s), aplica **Reposo** global (`uclamp 0.00/55.00 bg:20.00`, GPU sin pisos) y restaura en ≤ 3 s al encender la pantalla.
4. **Gobernador CPU EAS (`uclamp`) y GPU multi-SoC + freno térmico escalonado:**
   - **CPU:** gestiona `top-app` y `background` con respaldo stock por arranque en `/dev/.zram_lux_stock`.
   - **GPU:** soporta **MediaTek (`ged/hal`)**, **Snapdragon Adreno (`kgsl-3d0`)** y **`devfreq` genérico** con frecuencias reales.
   - **Térmica con histéresis:** aplica recorte **N1** (`75 °C` silicio sostenido 6 s o `42.0 °C` batería) y **N2** (`83 °C` silicio sostenido 6 s o `44.5 °C` batería) por encima de cualquier perfil.
5. **WebUI nativa + protocolo LuxNet (LXP):**
   - Servidor local `127.0.0.1` en puerto efímero autenticado con token root `0600` y tolerante a desconexiones abruptas (`Broken pipe`).

## Perfiles en caliente (sin reiniciar)

### ZRAM
| Perfil | `threshold` | Enfriamiento | Freno PSI (`avg10`) | Enfoque |
| :--- | :---: | :---: | :---: | :--- |
| **Suave** | 2048 B | 300 s | 3.0 | Mínimo uso de CPU |
| **Equilibrado** | 1024 B | 180 s | 5.0 | Balance diario (por defecto) |
| **Agresivo** | 512 B | 90 s | 8.0 | Máxima densidad de RAM |

### CPU / GPU / Memoria
| Perfil | CPU (`top-app` / `bg`) | GPU | Memoria (DRAM / VM / ZRAM) |
| :--- | :--- | :--- | :--- |
| **Auto** *(por defecto)* | Cambia entre Diario, Juegos y Reposo | Adaptativa (GPU + CPU) y pantalla | Activa impulso solo en Juegos |
| **Ahorro** | `0% / 75%` · `bg 30%` | Techo recortado ~40% | Stock · ZRAM normal |
| **Diario** | `10% / max` · `bg 50%` | Libre con freno térmico N1/N2 | Stock · ZRAM normal |
| **Juegos** | `30% / max` · `bg 25%` | Piso moderado + freno N1/N2 | Piso DRAM (en N0) · VM `40/35` · ZRAM pausado |
| **Reposo** *(automático)* | `0% / 55%` · `bg 20%` | Techo recortado sin pisos | Stock · ZRAM prioritario |

## Requisitos

- Dispositivo **ARM64 (`aarch64`)** con **Android 14+ (API 34+)** y `/sys/block/zram0`.
- Root con **KernelSU**, **KernelSU-Next**, **APatch**, **Magisk** o una shell root temporal (`su`).
- No requiere flashear un kernel personalizado.

## Instalación

### Desde gestor de módulos (KernelSU / KernelSU-Next / APatch / Magisk)

1. Descarga `zram-lux-v1.5.0-arm64.zip` desde **Releases** (o actualiza directo por OTA si ya tienes `v1.2.0+`).
2. Instálalo desde tu gestor de root.
3. Responde los dos pasos con las teclas de volumen (espera 15 s por paso):
   - **`[1/2]` Tipo de root:** **Volumen +** *(por defecto)* para **Root nativo** (se activa al reiniciar) · **Volumen −** para **Root temporal** (activación inmediata en caliente sin reiniciar + lanzador `/data/local/tmp/zram-lux-activar.sh`).
   - **`[2/2]` Módulos CPU / GPU:** **Volumen +** *(por defecto)* para activar **CPU + GPU + Memoria** en modo **Auto** · **Volumen −** para iniciar **solo ZRAM** (activables después en la WebUI).
4. En **KernelSU / KernelSU-Next / APatch**, abre el botón **WebUI** en la tarjeta de **ZRAM Lux**.

### Root temporal puro (solo shell `su`, sin KernelSU ni Magisk)

Si tu dispositivo solo cuenta con una shell root temporal (ADB/Termux) sin gestor de módulos, descarga el `.zip` y `instalar-temporal.sh` desde **Releases** y ejecuta:

```sh
# Instalar con ZRAM + CPU + GPU + Memoria en modo Auto (o agrega --solo-zram)
su -c 'sh /sdcard/Download/instalar-temporal.sh /sdcard/Download/zram-lux-v1.5.0-arm64.zip'

# Atajos creados automaticamente en /data/local/tmp/
su -c '/data/local/tmp/zram-lux-ctl.sh estado'
su -c '/data/local/tmp/zram-lux-activar.sh'   # Reactivar tras reiniciar y recuperar temp-root
su -c '/data/local/tmp/zram-lux-detener.sh'   # Restaura CPU/GPU/DRAM/VM stock y detiene el demonio
```

> **Nota:** Si tu ROM incluye "Extensión de memoria" (swap en almacenamiento UFS), es recomendable dejarla en **Desactivado** para no reservar almacenamiento sin uso mientras ZRAM Lux gestiona `zram0`.

## Control por terminal (LuxNet CLI)

```sh
# Telemetría completa (JSON)
su -c '/data/adb/modules/zram_lux/bin/zram-ctl estado'

# Control ZRAM
su -c '/data/adb/modules/zram_lux/bin/zram-ctl perfil agresivo'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl compactar'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl pausar'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl reanudar'

# Control CPU / GPU / Memoria
su -c '/data/adb/modules/zram_lux/bin/zram-ctl cpu on'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl gpu on'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl soc auto'
```

## Compilar desde fuente

```bash
./scripts/empaquetar.sh
```
