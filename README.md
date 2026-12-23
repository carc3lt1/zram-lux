# ZRAM Lux (`zram_lux`)

Módulo universal para **KernelSU, KernelSU-Next, APatch y Magisk** (`arm64-v8a`, Android 14+) que combina gestión adaptativa de **ZRAM (`LZ4 + ZSTD`)**, gobernador **CPU EAS (`uclamp`)** y control térmico-adaptativo de **GPU multi-SoC** en un solo demonio WebAssembly.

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
2. **Gobernador CPU EAS (`uclamp`) opcional:**
   - Ajusta `cpu.uclamp.min/max` y `latency_sensitive` en `top-app` y `background` respetando el scheduler del sistema (`sugov_ext`/`schedutil`).
   - Guarda los valores de fábrica por arranque en `/dev/.zram_lux_stock` y los restaura al instante al apagar el módulo.
3. **Gobernador GPU multi-SoC opcional:**
   - **MediaTek (`ged/hal`):** escala dinámicamente techos (`custom_upbound_gpu_freq`) y pisos (`custom_boost_gpu_freq`) sobre la tabla OPP del dispositivo.
   - **Snapdragon Adreno (`kgsl-3d0`) y `devfreq` genérico:** selecciona únicamente frecuencias válidas reales de `available_frequencies`.
   - Si un kernel no expone nodos escribibles, se desactiva limpio sin errores.
4. **Freno térmico escalonado con histéresis:**
   - Monitorea SoC, GPU y batería cada 5 s; aplica recorte progresivo **N1** (`75 °C` silicio o `42.0 °C` batería) y **N2** (`83 °C` silicio o `44.5 °C` batería) antes de que el thermal-engine provoque caídas bruscas de FPS.
5. **WebUI nativa + protocolo LuxNet (LXP):**
   - Servidor local `127.0.0.1` en puerto efímero autenticado con token root `0600` regenerado en cada arranque.
   - Dos pestañas (**ZRAM** y **CPU / GPU**) con telemetría en vivo, perfiles en caliente e interruptores independientes.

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
| **Ahorro** | `0% / 75%` · `bg 30%` | Techo recortado ~40% | Menor calor y consumo |
| **Diario** | `10% / max` · `bg 50%` | Libre con freno térmico N1/N2 | Fluidez sin desgaste térmico |
| **Juegos** | `30% / max` · `bg 25%` | Piso moderado + freno térmico N1/N2 | FPS estables en sesiones largas |

## Requisitos

- Dispositivo **ARM64 (`aarch64`)** con **Android 14+ (API 34+)** y `/sys/block/zram0`.
- Root con **KernelSU**, **KernelSU-Next**, **APatch** o **Magisk** (permanente o temporal).
- No requiere flashear un kernel personalizado.

## Instalación

1. Descarga `zram-lux-v1.3.0-arm64.zip` desde **Releases**.
2. Instálalo desde tu gestor de root (KernelSU / KernelSU-Next / APatch / Magisk).
3. Responde los dos pasos con las teclas de volumen (espera 15 s por paso):
   - **`[1/2]` Tipo de root:** **Volumen +** *(por defecto)* para **Root nativo** (se activa al reiniciar) · **Volumen −** para **Root temporal** (activación inmediata en caliente sin reiniciar + lanzador `/data/local/tmp/zram-lux-activar.sh`).
   - **`[2/2]` Módulos CPU / GPU:** **Volumen +** *(por defecto)* para activar **CPU + GPU** en perfil Diario · **Volumen −** para iniciar **solo ZRAM** (puedes encender CPU/GPU después desde la WebUI).
4. En **KernelSU / KernelSU-Next / APatch**, abre el botón **WebUI** en la tarjeta de **ZRAM Lux**.

> **Nota:** Si tu ROM incluye "Extensión de memoria" (swap en almacenamiento UFS), es recomendable dejarla en **Desactivado** para no reservar espacio de almacenamiento sin uso mientras ZRAM Lux gestiona `zram0`.

### Root temporal puro (solo shell `su`, sin KernelSU ni Magisk)

Si tu dispositivo solo cuenta con una shell root temporal (ADB/Termux) sin gestor de módulos, descarga el `.zip` y `instalar-temporal.sh` desde **Releases** y ejecuta:

```sh
# Instalar con ZRAM + CPU + GPU en perfil Diario (o agrega --solo-zram)
su -c 'sh /sdcard/Download/instalar-temporal.sh /sdcard/Download/zram-lux-v1.3.0-arm64.zip'

# Atajos creados automaticamente en /data/local/tmp/
su -c '/data/local/tmp/zram-lux-ctl.sh estado'
su -c '/data/local/tmp/zram-lux-activar.sh'   # Reactivar tras reiniciar y recuperar temp-root
su -c '/data/local/tmp/zram-lux-detener.sh'   # Restaura CPU/GPU stock y detiene el demonio
```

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
su -c '/data/adb/modules/zram_lux/bin/zram-ctl soc juegos'
```

## Compilar desde fuente

```bash
./scripts/empaquetar.sh
```
