# ZRAM Lux (`zram_lux`)

Plataforma universal para **KernelSU, KernelSU-Next, APatch, Magisk y root temporal puro** (`arm64-v8a`, Android 14+) escrita en [Lux](https://github.com/carc3lt1/lux-carc) y compilada a WebAssembly bajo sandbox estricto de capacidades (`pide`).

Coordina en un solo demonio offline gestión adaptativa de **ZRAM (`LZ4 + ZSTD`)**, gobernador **CPU EAS (`uclamp`)**, control **GPU multi-SoC**, **motor de memoria DRAM/VM**, **térmica predictiva**, **red de baja latencia**, **Caja Negra en SQLite** y **auto-calibración por restricciones con Lux Cronos**.

## Capturas de la WebUI

<p align="center">
  <img src="assets/webui-zram.jpg?v=2.4.0" width="31%" alt="ZRAM Lux WebUI - Pestaña ZRAM" />
  <img src="assets/webui-cpu-gpu.jpg?v=2.4.0" width="31%" alt="ZRAM Lux WebUI - Pestaña CPU y GPU" />
  <img src="assets/webui-cronos.jpg?v=2.4.0" width="31%" alt="ZRAM Lux WebUI - Pestaña Cronos y Copiloto IA" />
</p>
<p align="center"><sub><b>ZRAM</b> · <b>CPU / GPU</b> · <b>Cronos y Copiloto IA</b></sub></p>

## Qué incluye (`v2.5.1`)

1. **Cerebro Optimizador Lux Cronos (WASM puro):**
   - Motor de optimización por restricciones (`bin/zram-cronos`) que corre en aislamiento total (`pide cronos`, sin disco ni red).
   - Explora **144 universos** de configuración a partir de la RAM real y la huella térmica de tu teléfono para elegir el mejor equilibrio rendimiento/calor (`piso uclamp`, `umbral predictivo`, `reparto CPU/GPU` y `perfil ZRAM`).
   - Se ejecuta bajo demanda (botón en WebUI o CLI) y aplica el ajuste en caliente sin consumir CPU durante las partidas.
2. **Caja Negra Histórica en SQLite (`zram_lux.db`):**
   - Base de datos SQLite embebida en modo `WAL` acotada a su propia ruta mediante `pide base_datos`.
   - Acumula cada partida en RAM y guarda un único registro al salir: duración, picos de batería y SoC, carga promedio GPU/CPU, distribución térmica (`N0 / Predictivo / N1 / N2`) y **nota de estabilidad (0–100)**.
3. **ZRAM adaptativo coordinado (`LZ4 + ZSTD` + PSI):**
   - Calcula `disksize` (100% RAM física, tope 12 GiB) y `mem_limit` (~35% RAM, 768 MiB–4 GiB).
   - En kernels Linux 6.2+ con `CONFIG_ZRAM_MULTI_COMP` combina `lz4` en caliente + recompresión `zstd` en frío frenada por `PSI avg10`; en otros kernels degrada a `compact`.
   - Pausa recompresiones durante **Juegos** y adelanta limpieza al apagar la pantalla (**Reposo**).
4. **Térmica predictiva ($\Delta T / \Delta t$) + Presupuesto dinámico CPU/GPU:**
   - Calcula la velocidad de calentamiento en ventanas móviles (30 s batería / 15 s SoC) y aplica recorte preventivo suave antes del muro térmico del fabricante, respaldado por **N1** y **N2** con histéresis.
   - Reparte el margen térmico en `Juegos` (`Reparto GPU`, `Reparto CPU`, `Reparto Mixto`) según `cpu_max_mhz` real.
5. **Motor de memoria (DRAM/VM) y Red de baja latencia:**
   - **DRAM y VM:** telemetría `devfreq` (`dvfsrc`, `llcc`/`ddr`, `mif`), caché VM `swappiness=40` / `vfs_cache_pressure=35` y `read_ahead_kb=1024` solo en `Juegos` con respaldo stock único por arranque.
   - **Red (`/proc/sys/net`):** `tcp_low_latency=1`, `tcp_notsent_lowat=16384` y `bbr` (si el kernel lo compila) solo en `Juegos`, restaurando todo exacto al salir.
6. **WebUI nativa de 3 pestañas + Transparencia `pide`:**
   - Controlada en tiempo real por **LuxNet (LXP)** con token root `0600` y auditoría visible de permisos del sandbox (sin acceso a `/data/data`, almacenamiento personal ni internet saliente).

## Perfiles en caliente (sin reiniciar)

### ZRAM
| Perfil | `threshold` | Enfriamiento | Freno PSI (`avg10`) | Enfoque |
| :--- | :---: | :---: | :---: | :--- |
| **Suave** | 2048 B | 300 s | 3.0 | Mínimo uso de CPU |
| **Equilibrado** | 1024 B | 180 s | 5.0 | Balance diario (por defecto) |
| **Agresivo** | 512 B | 90 s | 8.0 | Máxima densidad de RAM |

### CPU / GPU / Memoria / Red
| Perfil | CPU (`top-app` / `bg`) | GPU | Memoria, Red, Térmica y Caja Negra |
| :--- | :--- | :--- | :--- |
| **Auto** *(por defecto)* | Cambia entre Diario, Juegos y Reposo | Adaptativa (GPU + CPU) y pantalla | Activa impulsos y registro SQLite solo en Juegos |
| **Ahorro** | `0% / 75%` · `bg 30%` | Techo recortado ~40% | Stock · ZRAM normal |
| **Diario** | `10% / max` · `bg 50%` | Libre con predictivo + N1/N2 | Stock · ZRAM normal |
| **Juegos** | Calibrado por Cronos (`20–35% / max`) | Piso moderado *(dinámico)* | VM `40/35` · Red LL · ZRAM pausado · Sesión SQLite |
| **Reposo** *(automático)* | `0% / 55%` · `bg 20%` | Techo recortado sin pisos | Stock · ZRAM prioritario |

## Requisitos

- Dispositivo **ARM64 (`aarch64`)** con **Android 14+ (API 34+)** y `/sys/block/zram0`.
- Root con **KernelSU**, **KernelSU-Next**, **APatch**, **Magisk** o una shell root temporal (`su`).
- No requiere kernel personalizado.

## Instalación

### Desde gestor de módulos (KernelSU / KernelSU-Next / APatch / Magisk)

1. Descarga `zram-lux-v2.5.1-arm64.zip` desde **Releases** (o actualiza directo por OTA desde `v1.2.0+`).
2. Instálalo desde tu gestor de root y responde los dos pasos con volumen (15 s por paso):
   - **`[1/2]` Tipo de root:** **Volumen +** *(por defecto)* para **Root nativo** · **Volumen −** para **Root temporal** (en caliente sin reiniciar + lanzador `/data/local/tmp/zram-lux-activar.sh`).
   - **`[2/2]` Módulos CPU / GPU:** **Volumen +** *(por defecto)* para activar **CPU + GPU + Memoria + Red** en modo **Auto** · **Volumen −** para iniciar **solo ZRAM**.
3. En **KernelSU / KernelSU-Next / APatch**, abre **WebUI** en la tarjeta de **ZRAM Lux** (pestañas **ZRAM**, **CPU / GPU** y **Cronos**).

### Root temporal puro (solo shell `su`, sin KernelSU ni Magisk)

Descarga el `.zip` y `instalar-temporal.sh` desde **Releases** y ejecuta:

```sh
# Instalar con ZRAM + CPU + GPU + Memoria + Red + Cronos (o agrega --solo-zram)
su -c 'sh /sdcard/Download/instalar-temporal.sh /sdcard/Download/zram-lux-v2.5.1-arm64.zip'

# Atajos creados automaticamente en /data/local/tmp/
su -c '/data/local/tmp/zram-lux-ctl.sh estado'
su -c '/data/local/tmp/zram-lux-ctl.sh historial'
su -c '/data/local/tmp/zram-lux-cronos.sh'     # Explora 144 universos y calibra en caliente
su -c '/data/local/tmp/zram-lux-activar.sh'    # Reactivar tras reiniciar y recuperar temp-root
su -c '/data/local/tmp/zram-lux-detener.sh'    # Restaura stock y detiene el demonio
```

> **Nota:** Si tu ROM incluye "Extensión de memoria" (swap en almacenamiento UFS), es recomendable dejarla en **Desactivado** mientras ZRAM Lux gestiona `zram0`.

## Control por terminal (LuxNet CLI + Cronos)

```sh
# Telemetría, huella térmica e historial SQLite (JSON)
su -c '/data/adb/modules/zram_lux/bin/zram-ctl estado'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl huella'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl historial'

# Calibración matemática con Lux Cronos (144 universos en WASM puro)
su -c '/data/adb/modules/zram_lux/bin/zram-cronos'

# Control ZRAM y CPU/GPU
su -c '/data/adb/modules/zram_lux/bin/zram-ctl perfil equilibrado'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl compactar'
su -c '/data/adb/modules/zram_lux/bin/zram-ctl soc auto'
```

## Compilar desde fuente

```bash
./scripts/empaquetar.sh
```

## Limpieza en Reposo (Opcional, v2.5.0)

- **Gestión de apps de usuario al apagar la pantalla (`bin/zram-reposo`):** actúa únicamente sobre apps de usuario (`-3`) activas en RAM y viene desactivada por defecto.
- **Modos Suave (`am kill`) y Estricto (`am force-stop`):** con tiempo de gracia configurable (`0–15 min`, cancelable al desbloquear) y respeto opcional de audio/música activa.
- **Lista de denegación (Ignoradas):** protege automáticamente solo el teclado activo y el launcher por defecto; desde la pestaña **ZRAM** puedes buscar y marcar las apps que deseas mantener vivas (`reposo_ignorar.txt`, preservado en OTA).

## Copiloto Gemini (Opcional, v2.4.0)

- **100% opcional y aislado:** sin API Key el módulo opera completamente offline. `zram_gobernador.wasm` no declara permiso `red`; solo `zram_ia.wasm` accede a `generativelanguage.googleapis.com`.
- **Control térmico acotado:** la IA sugiere ajustes diferenciales sobre la última partida real y WebAssembly valida los límites físicos por RAM y temperatura antes de aplicarlos vía LuxNet.
- **Cuota y consumo protegidos:** el modo **Auto (<70)** limita a 4 consultas diarias con cooldown de 45 min, se difiere si hay un juego activo y usa **Cronos** local como respaldo sin conexión.
