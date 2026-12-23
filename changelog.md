# ZRAM Lux — Historial de cambios

## v1.3.0
- **Gobernador integrado de CPU y GPU en el mismo demonio Lux/WASM:**
  - **CPU (EAS `uclamp`):** ajuste dinámico de `top-app` y `background` sin pelear con `sugov_ext`, con respaldo de valores stock por arranque (`/dev/.zram_lux_stock`) y restauración limpia al desactivar.
  - **GPU multi-SoC:** autodetección de backend **MediaTek `ged/hal`** (índices OPP escalados dinámicamente), **Snapdragon Adreno `kgsl-3d0`** y **`devfreq` genérico** usando frecuencias exactas de `available_frequencies`.
  - **Freno térmico escalonado con histéresis:** recorte progresivo N1/N2 ante picos de silicio (`75 °C / 83 °C`) o batería (`42.0 °C / 44.5 °C`), con relajación suave para evitar oscilaciones y detección priorizada del sensor `battery`.
- **WebUI con pestañas (`ZRAM` y `CPU / GPU`):** telemetría en vivo de frecuencias por clúster, frecuencia/carga GPU, sensores térmicos (con estado `reposo` en autosuspensión), perfiles `Ahorro / Diario / Juegos` e interruptores independientes por **LuxNet LXP**.
- **Instalador dual de 2 pasos por teclas de volumen:**
  - `[1/2]` **Volumen +** Root nativo / **Volumen −** Root temporal en caliente (sin reiniciar).
  - `[2/2]` **Volumen +** Activar CPU + GPU en perfil Diario / **Volumen −** Solo ZRAM (activables después en WebUI).
- **Soporte OTA (`updateJson`):** manifiesto `update.json` sincronizado para KernelSU, KernelSU-Next, APatch y Magisk.

## v1.2.0
- Instalador dual por teclas de volumen (`Vol+` root nativo / `Vol−` activación en caliente para root temporal) + soporte `--ahora` en `service.sh`.
- Manifiesto inicial `update.json` para actualizaciones automáticas OTA.

## v1.1.0
- WebUI nativa 100% offline (`webroot/index.html`) para KernelSU / KernelSU-Next / APatch.
- Control y telemetría en vivo mediante protocolo **LuxNet (LXP)** autenticado con token root `0600`.
- Perfiles ZRAM en caliente (`suave`, `equilibrado`, `agresivo`), compactación manual y pausa sin reiniciar.

## v1.0.0
- Lanzamiento inicial universal ARM64 (Android 14+): cálculo dinámico de `disksize`/`mem_limit`, doble capa `LZ4 + ZSTD` con degradación automática y freno por PSI.
