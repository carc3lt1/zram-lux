# ZRAM Lux (`zram_lux`)

Módulo universal para **KernelSU, KernelSU-Next, APatch, Magisk y root temporal puro** (`arm64-v8a`, Android 14+) que coordina en un solo demonio WebAssembly gestión adaptativa de **ZRAM (`LZ4 + ZSTD`)**, gobernador **CPU EAS (`uclamp`)**, control **GPU multi-SoC**, **motor de memoria DRAM/VM**, **térmica predictiva**, **presupuesto térmico dinámico**, **red de baja latencia** y **pausa térmica de carga**.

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
2. **Térmica predictiva ($\Delta T / \Delta t$) + freno escalonado N1/N2:**
   - Calcula la velocidad de calentamiento en ventanas móviles (30 s batería / 15 s SoC) dentro del propio binario WASM.
   - Aplica un recorte preventivo suave (~10% CPU / ~15% GPU) cuando la temperatura sube rápido antes de tocar el muro térmico del fabricante, manteniendo los FPS más planos en partidas largas.
   - Respaldo escalonado con histéresis en **N1** (`75 °C` silicio sostenido 6 s o `42.0 °C` batería) y **N2** (`83 °C` silicio o `44.5 °C` batería).
3. **Presupuesto térmico dinámico en `Juegos` (CPU vs GPU):**
   - Detecta automáticamente `cpu_max_mhz` real de cada equipo para evaluar carga porcentual universal.
   - Reparte el margen térmico cada 9 s confirmados: **Reparto GPU** (recorta CPU holgada cuando la GPU está saturada), **Reparto CPU** (recorta GPU ligera cuando la CPU está al límite) o **Reparto Mixto**.
4. **Motor de memoria universal (DRAM + Caché VM + `read_ahead_kb`):**
   - **Bus DRAM (`devfreq`):** telemetría en vivo en `dvfsrc` (MediaTek), `llcc`/`ddr` (Snapdragon) y `mif` (Exynos/Tensor); aplica piso moderado (~45%) solo en **Juegos** con **Térmico N0** cuando el gobernador `devfreq` es autónomo (respeta PowerHAL en kernels `userspace`).
   - **Caché gráfico en RAM (`/proc/sys/vm`):** ajusta `swappiness=40` y `vfs_cache_pressure=35` durante **Juegos** para retener texturas y caché de shaders en RAM, restaurando los valores stock exactos al salir.
   - **Lectura anticipada inteligente:** eleva `read_ahead_kb` de `/data` a `1024 KB` en **Juegos** solo si el stock es inferior.
5. **Red de baja latencia (`/proc/sys/net`) + Pausa térmica de carga en `Juegos`:**
   - **Red online:** activa `tcp_low_latency=1`, `tcp_notsent_lowat=16384` y `bbr` (si el kernel lo soporta) únicamente durante **Juegos**, restaurando el stock exacto al salir.
   - **Protección de batería:** si juegas conectado y la batería alcanza `40.5 °C`, pausa temporalmente la entrada de carga (`input_suspend` / `charging_enabled`) y la reanuda sola al bajar a `38.5 °C`, al salir del juego o al apagar la pantalla.
6. **Modo `Auto` inteligente + `Reposo` por pantalla apagada (cero procesos externos):**
   - Sin `dumpsys`: cruza carga/reloj GPU con la frecuencia pico de CPU para detectar juegos incluso en gráficos bajos, sin falsos positivos en escritorio o video.
   - Al apagar la pantalla (`brightness == 0` por ~9 s), aplica **Reposo** global (`uclamp 0.00/55.00 bg:20.00`, GPU sin pisos) y restaura en ≤ 3 s al encenderla.
7. **WebUI nativa + protocolo LuxNet (LXP):**
   - Servidor local `127.0.0.1` en puerto efímero autenticado con token root `0600` y tolerante a desconexiones abruptas (`Broken pipe`).

## Perfiles en caliente (sin reiniciar)

### ZRAM
| Perfil | `threshold` | Enfriamiento | Freno PSI (`avg10`) | Enfoque |
| :--- | :---: | :---: | :---: | :--- |
| **Suave** | 2048 B | 300 s | 3.0 | Mínimo uso de CPU |
| **Equilibrado** | 1024 B | 180 s | 5.0 | Balance diario (por defecto) |
| **Agresivo** | 512 B | 90 s | 8.0 | Máxima densidad de RAM |

### CPU / GPU / Memoria / Red
| Perfil | CPU (`top-app` / `bg`) | GPU | Memoria, Red y Térmica |
| :--- | :--- | :--- | :--- |
| **Auto** *(por defecto)* | Cambia entre Diario, Juegos y Reposo | Adaptativa (GPU + CPU) y pantalla | Activa todos los impulsos solo en Juegos |
| **Ahorro** | `0% / 75%` · `bg 30%` | Techo recortado ~40% | Stock · ZRAM normal |
| **Diario** | `10% / max` · `bg 50%` | Libre con predictivo + N1/N2 | Stock · ZRAM normal |
| **Juegos** | `30% / max` · `bg 25%` *(dinámico)* | Piso moderado *(dinámico)* | VM `40/35` · Red baja latencia · Pausa carga ≥40.5 °C · ZRAM pausado · Reparto CPU/GPU |
| **Reposo** *(automático)* | `0% / 55%` · `bg 20%` | Techo recortado sin pisos | Stock · ZRAM prioritario |

## Requisitos

- Dispositivo **ARM64 (`aarch64`)** con **Android 14+ (API 34+)** y `/sys/block/zram0`.
- Root con **KernelSU**, **KernelSU-Next**, **APatch**, **Magisk** o una shell root temporal (`su`).
- No requiere flashear un kernel personalizado.

## Instalación

### Desde gestor de módulos (KernelSU / KernelSU-Next / APatch / Magisk)

1. Descarga `zram-lux-v1.7.0-arm64.zip` desde **Releases** (o actualiza directo por OTA si ya tienes `v1.2.0+`).
2. Instálalo desde tu gestor de root.
3. Responde los dos pasos con las teclas de volumen (espera 15 s por paso):
   - **`[1/2]` Tipo de root:** **Volumen +** *(por defecto)* para **Root nativo** (se activa al reiniciar) · **Volumen −** para **Root temporal** (activación inmediata en caliente sin reiniciar + lanzador `/data/local/tmp/zram-lux-activar.sh`).
   - **`[2/2]` Módulos CPU / GPU:** **Volumen +** *(por defecto)* para activar **CPU + GPU + Memoria + Red** en modo **Auto** · **Volumen −** para iniciar **solo ZRAM** (activables después en la WebUI).
4. En **KernelSU / KernelSU-Next / APatch**, abre el botón **WebUI** en la tarjeta de **ZRAM Lux**.

### Root temporal puro (solo shell `su`, sin KernelSU ni Magisk)

Descarga el `.zip` y `instalar-temporal.sh` desde **Releases** y ejecuta:

```sh
# Instalar con ZRAM + CPU + GPU + Memoria + Red en modo Auto (o agrega --solo-zram)
su -c 'sh /sdcard/Download/instalar-temporal.sh /sdcard/Download/zram-lux-v1.7.0-arm64.zip'

# Atajos creados automaticamente en /data/local/tmp/
su -c '/data/local/tmp/zram-lux-ctl.sh estado'
su -c '/data/local/tmp/zram-lux-activar.sh'   # Reactivar tras reiniciar y recuperar temp-root
su -c '/data/local/tmp/zram-lux-detener.sh'   # Restaura CPU/GPU/DRAM/VM/Red/Carga stock y detiene el demonio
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

# Control CPU / GPU / Memoria / Red
su -c '/data/adb/modules/zram_lux/bin/zram-ctl cpu on'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl gpu on'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl soc auto'
```

## Compilar desde fuente

```bash
./scripts/empaquetar.sh
```
