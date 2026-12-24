# ZRAM Lux — Historial de cambios

## v1.7.0
- **Perfil de baja latencia de red en `Juegos` (`/proc/sys/net`):**
  - Agrega el permiso `pide archivos "/proc/sys/net"` con respaldo stock único por arranque en `/dev/.zram_lux_net_stock`.
  - Durante **Juegos**, activa `tcp_low_latency=1`, reduce `tcp_notsent_lowat=16384` para eliminar *bufferbloat* en partidas online y habilita `bbr` si el kernel lo compila pero usa otro algoritmo por defecto.
  - Restaura todos los parámetros stock exactos al volver a `Diario`/`Auto` o al detener/desinstalar el módulo.
- **Pausa térmica de carga en `Juegos` (universal con histéresis):**
  - Detecta automáticamente `input_suspend`, `charging_enabled`, `battery_charging_enabled` o `mmi_charging_enable` bajo `/sys/class/power_supply/battery`.
  - Si juegas conectado al cargador y la batería alcanza **`40.5 °C`**, pausa la entrada de carga para evitar picos térmicos y la reanuda sola al bajar a **`38.5 °C`**, al salir de `Juegos`, al apagar la pantalla o al detener/desinstalar.
- **WebUI v1.7.0:** muestra `Red LL` y `Carga pausada` en vivo dentro de la tarjeta de Motor de Memoria cuando están activos.

## v1.6.0
- Térmica predictiva ($\Delta T / \Delta t$) en ventanas móviles (30 s batería / 15 s SoC) con recorte preventivo suave antes del muro térmico del fabricante.
- Presupuesto térmico dinámico en `Juegos` (`Reparto GPU`, `Reparto CPU`, `Reparto Mixto`) usando `cpu_max_mhz` real y DRAM `devfreq` inteligente (respeta PowerHAL en kernels `userspace`).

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
