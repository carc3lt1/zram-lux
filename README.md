# ZRAM Lux (`zram_lux`)

Módulo universal para **KernelSU, KernelSU-Next, APatch, Magisk y root temporal puro** (`arm64-v8a`, Android 14+) que combina gestión adaptativa de **ZRAM (`LZ4 + ZSTD`)**, gobernador **CPU EAS (`uclamp`)** y control inteligente de **GPU multi-SoC** en un solo demonio WebAssembly.

Está compilado con [Lux](https://github.com/carc3lt1/lux-carc) bajo sandbox estricto de capacidades (`pide`), con **WebUI nativa 100% offline** controlada en tiempo real mediante el protocolo interno **LuxNet (LXP)** y actualizaciones automáticas OTA (`updateJson`).

## Capturas de la WebUI

| Pestaña ZRAM | Pestaña CPU / GPU |
| :---: | :---: |
| <img src="assets/webui-zram.jpg" width="280" alt="ZRAM Lux WebUI - Pestaña ZRAM"> | <img src="assets/webui-cpu-gpu.jpg" width="280" alt="ZRAM Lux WebUI - Pestaña CPU y GPU"> |

## Qué incluye

1. **ZRAM adaptativo (`LZ4 + ZSTD` + freno PSI):**
   - Calcula `disksize` (100% de la RAM física, tope 12 GiB) y `mem_limit` (~35% de la RAM, entre 768 MiB y 4 GiB) según `MemTotal`.
   - En kernels Linux 6.2+ con `CONFIG_ZRAM_MULTI_COMP`, absorbe swap caliente con `lz4` y recomprime páginas inactivas con `zstd` (`recompress + compact`) solo cuando la presión `PSI avg10` está por debajo del límite del perfil.
   - En kernels sin `zstd`/`recomp_algorithm`, degrada automáticamente a `mem_limit` + compactación segura (`modo=compact`).
2. **Modo `Auto` inteligente + `Reposo` por pantalla apagada (cero procesos externos):**
   - Lee directamente nodos del kernel sin ejecutar `dumpsys`: en **Auto**, mantiene **Diario** en uso cotidiano, sube a **Juegos** al detectar carga 3D sostenida (doble vía frecuencia + utilización sin falsos positivos en escritorio) y vuelve solo a **Diario** tras ~18 s de baja carga.
   - Al detectar pantalla apagada (`brightness == 0` por ~9 s), aplica **Reposo** global (`uclamp 0.00/55.00 bg:20.00`, GPU sin pisos) y despierta en ≤ 3 s al encender la pantalla. Si el kernel no expone brillo legible, se desactiva limpio sin errores.
3. **Gobernador CPU EAS (`uclamp`) y GPU multi-SoC opcionales:**
   - **CPU:** ajusta `top-app` y `background` respetando `sugov_ext`/`schedutil`, con respaldo stock por arranque en `/dev/.zram_lux_stock` y restauración limpia al apagar.
   - **GPU:** soporta **MediaTek (`ged/hal`)**, **Snapdragon Adreno (`kgsl-3d0`)** y **`devfreq` genérico** usando frecuencias reales del dispositivo.
4. **Freno térmico escalonado con histéresis:**
   - Monitorea SoC, GPU y batería cada 3 s; aplica recorte progresivo **N1** (`75 °C` silicio sostenido 6 s o `42.0 °C` batería) y **N2** (`83 °C` silicio sostenido 6 s o `44.5 °C` batería) por encima de cualquier perfil.
5. **WebUI nativa + protocolo LuxNet (LXP):**
   - Servidor local `127.0.0.1` en puerto efímero autenticado con token root `0600` regenerado en cada arranque.

## Perfiles en caliente (sin reiniciar)

### ZRAM
| Perfil | `threshold` | Enfriamiento | Freno PSI (`avg10`) | Enfoque |
| :--- | :---: | :---: | :---: | :--- |
| **Suave** | 2048 B | 300 s | 3.0 | Mínimo uso de CPU |
| **Equilibrado** | 1024 B | 180 s | 5.0 | Balance diario (por defecto) |
| **Agresivo** | 512 B | 90 s | 8.0 | Máxima densidad de RAM |

### CPU / GPU
| Perfil | CPU (`top-app` / `bg`) | GPU | Enfoque |
| :--- | :--- | :--- | :--- |
| **Auto** *(por defecto)* | Cambia entre Diario, Juegos y Reposo | Adaptativa según carga 3D y pantalla | Automático sin intervención manual |
| **Ahorro** | `0% / 75%` · `bg 30%` | Techo recortado ~40% | Menor calor y consumo |
| **Diario** | `10% / max` · `bg 50%` | Libre con freno térmico N1/N2 | Fluidez sin desgaste térmico |
| **Juegos** | `30% / max` · `bg 25%` | Piso moderado + freno térmico N1/N2 | FPS estables en sesiones largas |
| **Reposo** *(automático)* | `0% / 55%` · `bg 20%` | Techo recortado sin pisos | Pantalla apagada (`brightness == 0`) |

## Requisitos

- Dispositivo **ARM64 (`aarch64`)** con **Android 14+ (API 34+)** y `/sys/block/zram0`.
- Root con **KernelSU**, **KernelSU-Next**, **APatch**, **Magisk** o una shell root temporal (`su`).
- No requiere flashear un kernel personalizado.

## Instalación

### Desde gestor de módulos (KernelSU / KernelSU-Next / APatch / Magisk)

1. Descarga `zram-lux-v1.4.0-arm64.zip` desde **Releases**.
2. Instálalo desde tu gestor de root.
3. Responde los dos pasos con las teclas de volumen (espera 15 s por paso):
   - **`[1/2]` Tipo de root:** **Volumen +** *(por defecto)* para **Root nativo** (se activa al reiniciar) · **Volumen −** para **Root temporal** (activación inmediata en caliente sin reiniciar + lanzador `/data/local/tmp/zram-lux-activar.sh`).
   - **`[2/2]` Módulos CPU / GPU:** **Volumen +** *(por defecto)* para activar **CPU + GPU** en modo **Auto** · **Volumen −** para iniciar **solo ZRAM** (activables después en la WebUI).
4. En **KernelSU / KernelSU-Next / APatch**, abre el botón **WebUI** en la tarjeta de **ZRAM Lux**.

### Root temporal puro (solo shell `su`, sin KernelSU ni Magisk)

Si tu dispositivo solo cuenta con una shell root temporal (ADB/Termux) sin gestor de módulos, descarga el `.zip` y `instalar-temporal.sh` desde **Releases** y ejecuta:

```sh
# Instalar con ZRAM + CPU + GPU en modo Auto (o agrega --solo-zram)
su -c 'sh /sdcard/Download/instalar-temporal.sh /sdcard/Download/zram-lux-v1.4.0-arm64.zip'

# Atajos creados automaticamente en /data/local/tmp/
su -c '/data/local/tmp/zram-lux-ctl.sh estado'
su -c '/data/local/tmp/zram-lux-activar.sh'   # Reactivar tras reiniciar y recuperar temp-root
su -c '/data/local/tmp/zram-lux-detener.sh'   # Restaura CPU/GPU stock y detiene el demonio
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

# Control CPU / GPU
su -c '/data/adb/modules/zram_lux/bin/zram-ctl cpu on'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl gpu on'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl soc auto'
```

## Compilar desde fuente

```bash
./scripts/empaquetar.sh
```
