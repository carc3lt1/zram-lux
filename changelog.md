# ZRAM Lux — Historial de cambios

## v1.6.0
- **Térmica predictiva ($\Delta T / \Delta t$ — Nivel Preventivo):**
  - Mide en tiempo real dentro del demonio WASM la pendiente de calentamiento de batería (ventana móvil de 30 s) y SoC (15 s) sin crear procesos ni consumir RAM extra.
  - En `Térmico N0`, si detecta subida rápida de temperatura (`>= +0.8 °C/min` desde `39.0 °C`, `>= +0.4 °C/min` desde `40.8 °C`, o `+2.5 °C` en 15 s en SoC desde `70.0 °C`), aplica un recorte preventivo suave (~10% techo CPU y ~15% GPU, soltando el piso DRAM desde `40.5 °C`) antes de llegar al muro térmico del fabricante.
- **Presupuesto térmico dinámico en `Juegos` (`CPU-bound` vs `GPU-bound`):**
  - `service.sh` detecta la frecuencia máxima real del CPU del equipo (`cpu_max_mhz`) para calcular porcentaje de carga universal en cualquier gama ARM64.
  - Tras 9 s de tendencia confirmada en `Juegos` (`N0`/`N1`): si la GPU está saturada con CPU holgada (`< 65%`), recorta techo CPU (`85%`/`75%`) para ceder margen térmico a GPU + DRAM (**Reparto GPU**); si la CPU supera `78%` con GPU ligera (`< 45%`), recorta techo/piso de GPU para priorizar CPU (**Reparto CPU**); con carga alta simultánea mantiene **Reparto Mixto**.
- **DRAM `devfreq` inteligente:** separa la telemetría en vivo (`dram_mhz`, siempre activa) del piso `min_freq`, omitiendo escrituras cuando el gobernador `devfreq` es `userspace` para no interferir con PowerHAL/firmware en MediaTek y conservando control activo en Snapdragon/Exynos.
- **WebUI v1.6.0:** muestra `PREDICTIVO` en la insignia térmica cuando entra el control preventivo, junto al reparto dinámico activo, estado DRAM (`DRAM auto` / `DRAM activo`) y la pendiente en vivo (`°C/m`) en la tarjeta de Motor de Memoria.

## v1.5.0
- Motor de memoria universal: bus DRAM (`devfreq`), caché VM (`swappiness=40`, `vfs_cache_pressure=35`) con respaldo stock único por arranque y `read_ahead_kb` inteligente en `/data`.
- Coordinación ZRAM ↔ Contexto (pausa automática durante `Juegos` y limpieza adelantada en `Reposo`) y modo `Auto` combinado GPU + CPU.

## v1.4.0
- Modo `Auto` inteligente sin `dumpsys` ni procesos externos, modo `Reposo` global por pantalla apagada (`brightness == 0`) y protección contra desconexiones abruptas (`Broken pipe`) en LuxNet.

## v1.3.0
- Gobernador CPU EAS (`uclamp`) y GPU multi-SoC (`ged/hal`, `kgsl-3d0`, `devfreq`) con freno térmico escalonado e histéresis, WebUI por pestañas, instalador dual de 2 pasos, OTA (`updateJson`) e `instalar-temporal.sh`.

## v1.2.0
- Instalador dual por teclas de volumen (`Vol+` nativo / `Vol−` temporal en caliente), soporte `--ahora` en `service.sh` y manifiesto `update.json`.

## v1.1.0
- WebUI nativa 100% offline y control/telemetría por protocolo **LuxNet (LXP)** con token root `0600`.

## v1.0.0
- Lanzamiento inicial universal ARM64 (Android 14+): ZRAM dinámico `LZ4 + ZSTD` con degradación automática y freno por PSI.
