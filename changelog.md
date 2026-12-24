# ZRAM Lux — Historial de cambios

## v1.5.0
- **Motor de memoria universal (DRAM + caché VM + `read_ahead_kb`):**
  - **Bus DRAM (`devfreq` universal):** detecta controladores `dvfsrc` (MediaTek), `llcc`/`ddr` (Snapdragon) y `mif` (Exynos/Tensor) bajo `/sys/devices`, aplica un piso moderado (~45% del máximo real) únicamente en **Juegos** con **Térmico N0**, y lo libera de inmediato en `N1`/`N2`, `Diario`, `Ahorro` o `Reposo`.
  - **Retención de shaders y texturas en RAM (`/proc/sys/vm`):** en **Juegos** ajusta `swappiness=40` y `vfs_cache_pressure=35` para evitar que el kernel expulse archivos gráficos a swap, restaurando los valores stock exactos al salir (respaldo único por arranque en `/dev/.zram_lux_mem_stock`).
  - **`read_ahead_kb` inteligente en `/data`:** sube la lectura anticipada a `1024 KB` durante **Juegos** solo si el valor stock del equipo es inferior (respeta intactos dispositivos con stock mayor).
- **Coordinación ZRAM ↔ Contexto:**
  - Congela automáticamente las recompresiones ZSTD y compactaciones mientras `soc_efectivo == "juegos"` (`estado: pausado_juegos`) para evitar micro-tirones.
  - Adelanta el ciclo de limpieza ZRAM 15 s después de apagar la pantalla (`reposo`).
- **Modo `Auto` mejorado (detección combinada GPU + CPU):**
  - Cruza utilización/reloj GPU con la frecuencia pico de CPU (`>= 1650 MHz`) para detectar también juegos en calidad gráfica baja o bajo freno térmico, evitando falsos positivos en video (YouTube) y escritorio.
- **WebUI v1.5.0:** nueva tarjeta en vivo **Motor de Memoria (DRAM / VM)** con frecuencia del bus, estado de impulso y valores actuales de `swappiness / vfs_cache_pressure`.
- **Restauración limpia:** `uninstall.sh` y `zram-lux-detener.sh` restauran los valores stock de DRAM, VM y `read_ahead_kb` al detener o desinstalar el módulo.

## v1.4.0
- Modo `Auto` inteligente (CPU / GPU) sin procesos externos ni `dumpsys` y modo `Reposo` global por pantalla apagada (`brightness == 0`).
- Captura de desconexiones abruptas (`Broken pipe`) en LuxNet, debounce térmico de 6 s para picos de silicio y arranque acelerado de `detectar_soc()`.
- WebUI v1.4.0 con selector `Auto / Ahorro / Diario / Juegos` e insignia del perfil efectivo.

## v1.3.0
- Gobernador integrado de CPU (EAS `uclamp`) y GPU multi-SoC (`ged/hal`, `kgsl-3d0`, `devfreq`) con freno térmico escalonado e histéresis.
- WebUI con pestañas (`ZRAM` y `CPU / GPU`), instalador dual de 2 pasos por teclas de volumen, soporte OTA (`updateJson`) e instalador standalone `instalar-temporal.sh`.

## v1.2.0
- Instalador dual por teclas de volumen (`Vol+` root nativo / `Vol−` activación en caliente para root temporal) + soporte `--ahora` en `service.sh` + `update.json`.

## v1.1.0
- WebUI nativa 100% offline (`webroot/index.html`) y control/telemetría por protocolo **LuxNet (LXP)** autenticado con token root `0600`.

## v1.0.0
- Lanzamiento inicial universal ARM64 (Android 14+): cálculo dinámico de `disksize`/`mem_limit`, doble capa `LZ4 + ZSTD` y freno por PSI.
