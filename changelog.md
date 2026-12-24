# ZRAM Lux — Historial de cambios

## v2.0.1
- **Hotfix de permisos y persistencia OTA:** `customize.sh` y `service.sh` fuerzan `0755` en `bin/lux`, `bin/zram-ctl` y `bin/zram-cronos`, `0644` en `webroot/index.html`, y preservan `zram_lux.db` (WAL) al actualizar desde KernelSU/APatch/Magisk.
- **WebUI fluida sin toques perdidos:** cola serial prioritaria con respaldo `sh`, sondeo inteligente (6 s y pausa en segundo plano), caché de pestaña `Cronos` en `0 ms` y barra de 3 pestañas alineada en una fila.
- **Ruta rápida de Cronos (~300 ms):** caché en RAM para `historial` en el demonio + exportación `huella.txt`, reduciendo la calibración completa de 5 a 2 invocaciones de `bin/lux`.
- **Filtro anti-falsos positivos en Caja Negra:** eleva la duración mínima de grabación de partida a **2 minutos (`≥ 120 s`)** para descartar ráfagas cortas o cargas del sistema.

## v2.0.0
- **Cerebro Optimizador Lux Cronos (`bin/zram-cronos` — WASM puro):**
  - Nuevo calibrador determinista 100% POSIX (`pide cronos`, sin disco ni red) que explora **144 universos** de configuración `(piso uclamp Juegos, umbral predictivo de batería, techo CPU en reparto GPU y perfil ZRAM)` a partir de la huella térmica real del dispositivo.
  - Aplica los parámetros ganadores en caliente vía LuxNet (`calibrar`) y los persiste entre reinicios sin sobrecargar el bucle de partidas.
- **Caja Negra persistente en SQLite (`zram_lux.db` en modo WAL):**
  - Nuevo permiso sandboxeado `pide base_datos "/data/adb/modules/zram_lux/zram_lux.db"`.
  - Acumula cada partida en RAM (cero escrituras mientras juegas) y guarda un resumen único al salir (duración, picos de batería/SoC, promedios GPU/CPU, tiempos en `N0 / Predictivo / N1 / N2`, pausa de carga, ahorro ZRAM y **nota de estabilidad 0–100**).
  - Nuevos comandos LuxNet: `huella`, `historial` y `calibrar`.
- **WebUI v2.0.0 (3 pestañas):**
  - Nueva pestaña **Cronos** con tarjeta de **Cerebro Cronos** (universos explorados/colapsados + botón **Calibrar con Cronos**), **Caja Negra · Últimas Partidas** con barra térmica segmentada y panel de **Transparencia Sandbox (`pide`)**.
  - Atajo adicional en root temporal: `/data/local/tmp/zram-lux-cronos.sh`.

## v1.7.0
- Perfil de baja latencia de red (`/proc/sys/net`: `tcp_low_latency=1`, `tcp_notsent_lowat=16384`, `bbr`) en `Juegos` con respaldo stock único por arranque y pausa térmica de carga con histéresis (`40.5 °C` / `38.5 °C`).

## v1.6.0
- Térmica predictiva ($\Delta T / \Delta t$) en ventanas móviles (30 s batería / 15 s SoC) y presupuesto térmico dinámico CPU vs GPU (`Reparto GPU / CPU / Mixto`).

## v1.5.0
- Motor de memoria universal (bus DRAM `devfreq`, caché VM `swappiness=40` / `vfs_cache_pressure=35` y `read_ahead_kb`), coordinación ZRAM ↔ Juegos/Reposo y modo `Auto` combinado GPU + CPU.

## v1.4.0
- Modo `Auto` inteligente sin `dumpsys`, modo `Reposo` por pantalla apagada (`brightness == 0`) y tolerancia a desconexiones abruptas en LuxNet.

## v1.3.0
- Gobernador CPU EAS (`uclamp`) y GPU multi-SoC (`ged`, `kgsl-3d0`, `devfreq`), WebUI por pestañas, instalador dual de 2 pasos, OTA (`updateJson`) e `instalar-temporal.sh`.

## v1.2.0
- Instalador dual por teclas de volumen (`Vol+` nativo / `Vol−` temporal), soporte `--ahora` en `service.sh` y `update.json`.

## v1.1.0
- WebUI nativa 100% offline y control/telemetría por protocolo **LuxNet (LXP)** con token root `0600`.

## v1.0.0
- Lanzamiento inicial universal ARM64 (Android 14+): ZRAM dinámico `LZ4 + ZSTD` con degradación automática y freno por PSI.
