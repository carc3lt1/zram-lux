# ZRAM Lux — Historial de cambios

## v2.7.2
- **Reinicio rápido opcional solo en modo Root temporal (`customize.sh`):** tras activar el módulo en caliente mediante botones de volumen, ofrece de forma opcional ejecutar `setprop ctl.restart zygote` (conservando kernel y temp-root, con `Volumen +` para omitir por defecto y `Volumen -` para programar el reinicio diferido 5 s al finalizar el instalador). En modo Root nativo no muestra la pregunta.
- **Banner dinámico en instalador (`customize.sh`):** lee la versión directamente desde `module.prop` en lugar del texto fijo `v1.4.0`.

## v2.7.1
- **ZRAM Lux Reposo Estricto reforzado y anti-prestart (`bin/zram-reposo`, `uninstall.sh`):** en modo Estricto aplica `am set-standby-bucket restricted`, `am make-uid-idle` y desactiva automáticamente `persist.sys.preload.enable`, `persist.sys.prestart.proc` y `persist.sys.prestart.feedback.enable` en HyperOS/Android 16–17 para impedir que el sistema reviva apps cerradas al tocar el ícono o Recientes, con respaldo en `reposo_prestart_orig.txt` y restauración automática al pasar a Suave, desactivar o desinstalar.
- **Estabilidad de permisos y vigilante único (`customize.sh`, `service.sh`, `bin/zram-reposo`):** asegura `chmod 0755` para `bin/zram-reposo` y `bin/zram-juegos` y añade candado PID en `vigilar` para evitar procesos duplicados.
- **Correcciones en WebUI (`webroot/index.html`):** corrige la condición de carrera que dejaba vacía la lista de **Caja Negra** aun con partidas guardadas en SQLite, actualiza el encabezado del motor y de Cronos a **Lux AOT Turbo (`LXZ1`)** y refleja el modo Reposo Estricto anti-prestart.

## v2.7.0
- **Motor actualizado a Lux v5.6.0 con Cranelift AOT (`LXZ1` + Zstd-19):** `zram_gobernador.lxz`, `zram_cli.lxz` y `zram_ia.lxz` ahora se ejecutan como código máquina ARM64 nativo precompilado con sobre de capacidades `LXA1` (SHA-256), eliminando la sobrecarga del intérprete `wasmi` y reduciendo el peso combinado de los módulos de `176 KB` a `124 KB`.
- **Respaldo automático `.lxz` → `.wasm`:** `service.sh`, `bin/zram-ctl` y `bin/zram-ia` priorizan los contenedores AOT `.lxz` con caída automática a `.wasm`, y `customize.sh` + `scripts/instalar-temporal.sh` limpian binarios heredados en actualizaciones en caliente.
- **Empaquetado AOT automatizado (`scripts/empaquetar.sh`):** genera manifiestos con permisos de mínimo privilegio extraídos de cada fuente `.lux` y compila los tres objetivos con `--aot --nivel 19`.

## v2.6.0
- **Perfilador universal de hardware (`bin/zram-hw`):** detecta por arranque el SoC, gama/tier de RAM, topología CPU, algoritmo ZRAM y capacidades reales del kernel (`uclamp`, `cpuctl_bg`, `compact`, `PSI`, `GPU`, sensores térmicos, `solo_zram` y `Reposo`), con doble candado en prompt y `zram_ia.wasm` para que la IA nunca intente tocar funciones no soportadas por el dispositivo.
- **Copiloto IA forense con SQLite nativo y ciclo cerrado (`bin/zram-ia` + `src/zram_ia.lux`):**
  - Telemetría real de `/sys/block/zram0/mm_stat` (ratio y ahorro real), `/proc/meminfo`, `/proc/pressure/*`, deltas por minuto de `/proc/vmstat` (`pgmajfault`, `pswpin`, `pswpout`, `oom_kill`), batería/corriente, top apps por RAM y estado de Reposo.
  - Consulta nativa de la Caja Negra `zram_lux.db` desde `zram_ia.wasm` (`pide base_datos`).
  - Evaluación Antes vs. Después de cada ajuste (`MEJORO` / `EMPEORO` / `NEUTRO`) con auto-rollback seguro ante degradación severa.
- **Consultor forense en vivo (`bin/zram-ia preguntar`) y WebUI:** panel de hardware detectado, caja de análisis forense y chat de solo lectura con 4 chips rápidos en la pestaña Cronos/IA.
- **Tolerancia a alta demanda de la API Gemini:** reintentos automáticos en caliente ante `503`/`429`/`5xx`, reintento diferido en WebUI y backoff progresivo (`3 → 6 → 12 → 25 min`) con respaldo Cronos en modo automático.

## v2.5.1
- **ZRAM Lux Reposo más efectivo y ligero (`bin/zram-reposo`):**
  - Compatibilidad con **Apps Duales / perfiles secundarios** (`am force-stop --user all` y `am kill --user all`).
  - En modo **Estricto** aplica `am set-inactive` antes de `force-stop` para frenar reinicios inmediatos de servicios y trabajos pendientes; en modo **Suave** usa `am make-uid-idle` + `am kill`.
  - **Conteo real verificado:** vuelve a comprobar procesos tras 1 segundo para reportar cierres efectivos y mostrar en el toast de la WebUI si alguna app revivió por enlace del sistema.
  - **Detección de pantalla optimizada:** lee primero `brightness` en `sysfs` (0% CPU extra con pantalla encendida) y usa `dumpsys power` (`Asleep`/`Dozing`/`OFF`) solo como respaldo en dispositivos AOD/HyperOS sin `sysfs` legible.

## v2.5.0
- **ZRAM Lux Reposo (`bin/zram-reposo`):** limpieza automática de apps de usuario (`pm list packages -3`) activas en RAM al apagar la pantalla, desactivada por defecto y sin ampliar el sandbox `pide` del gobernador.
- **Dos modos y tiempo de gracia (`0–15 min`):** modo **Suave** (`am kill`, conserva notificaciones push) y **Estricto** (`am force-stop`), con cancelación inmediata si vuelves a encender la pantalla antes del tiempo de gracia y opción para respetar audio/música en reproducción.
- **Lista de denegación (Ignoradas) en WebUI:** protección base mínima (teclado activo + launcher por defecto) y selector con buscador para ignorar tus apps importantes (`reposo_ignorar.txt`), con preservación automática en OTA (`customize.sh` e `instalar-temporal.sh`) y botones **Simular** / **Limpiar ahora**.

## v2.4.0 (2026-12-25)

### Gestor de juegos en WebUI y Caja Negra identificada por juego
- **Caja Negra con nombre del juego:** migración automática sin pérdida en `zram_lux.db` (`juego_pkg`); cada partida muestra el juego detectado junto a su paquete.
- **Listado de juegos conocidos y manuales (`bin/zram-juegos`):** la pestaña CPU/GPU muestra los juegos detectados automáticamente por Android (`juegos_auto.txt`), los agregados manualmente (`juegos_extra.txt`) con botón para quitar y un cuadro para añadir emuladores o APKs sin bandera `GAME`.
- **Frecuencia Auto ajustable por minuto (`1–180 min`):** barra deslizable en la WebUI (`ia_intervalo_min.txt`, preservada en OTA) con tope diario dinámico, pausa durante partidas y paso automático a 60 min al apagar pantalla (restaurando tu valor al encenderla).
- **Memoria circular del Copiloto (`ia_memoria.txt`):** conserva las últimas 12 interacciones resumidas (telemetría + ajuste aplicado) para dar contexto a Gemini y evitar oscilaciones, con botón para reiniciarla desde la WebUI.
- **Recarga en caliente sin reiniciar:** cualquier paquete agregado o quitado desde la WebUI refresca al vigilante por eventos de forma inmediata mediante `.juegos_dirty`.

## v2.3.0 (2026-12-25)

### Detección universal de juegos en 3 capas (0% falsos positivos en PiP)
- **Vigilante por eventos AOSP (`service.sh`):** escucha `logcat -b events` con filtro nativo (`wm_set_resumed_activity` / `am_focused_activity`), durmiendo en `read` con 0% de CPU y sin sondeo a `dumpsys`.
- **Lista automática multi-Android:** detecta juegos instalados vía `dumpsys game` (Android 12+), respaldo `dumpsys package` (Android 8–11) y lista manual opcional `juegos_extra.txt` (conservada en OTA), refrescando solo al instalar apps nuevas.
- **Candado físico de frecuencia GPU (`zram_gobernador.wasm`):** corrige los falsos positivos en video flotante (PiP) y UI a reloj mínimo tanto en MediaTek (`ged`) como en Qualcomm (`kgsl`), actuando como respaldo automático si `logd` no está disponible.
- **WebUI y ciclo de vida limpio:** expone `det_juegos` (`eventos`/`gpu`) y `juego_pkg` en el estado de LuxNet y en la tarjeta Auto; `instalar-temporal.sh` cierra `juegos_watcher.pid` y sus procesos hijos al detener o desinstalar.

## v2.2.0 (2026-12-24)

### Control real del kernel por Copiloto Gemini (Diario y Juegos)
- Nuevo comando LuxNet `ajustar_ia` en `zram_gobernador.wasm` con efecto inmediato sobre `/dev/cpuctl/background/cpu.uclamp.max` (`bg_diario`), `/proc/sys/vm/swappiness`, `/proc/sys/vm/vfs_cache_pressure` y compactación ZRAM bajo demanda.
- Persistencia en `ia_tuning.txt` (conservado en OTA por `customize.sh`) respetando el perfil afinado al entrar y salir de Juegos.
- Escala térmica real en modo predictivo (`term_prev == 1`): `aplicar_cpu_perfil` ahora deriva los topes desde `cronos_uclamp` y `cronos_techo_rep` en lugar de sobreescribirlos con constantes fijas.
- Contexto dual en vivo (`bin/zram-ia` + `zram_ia.wasm`): evalúa estado actual en tiempo real (modo, batería, SoC, ZRAM, huge, PSI, VM y bg) separado del historial de partidas, eliminando falsas alertas.
- Salida verificable en la WebUI: compara `zram-ctl estado` antes y después para mostrar el diff real aplicado por el kernel (`Aplicado: ...` o `Sin cambios (optimo)`).

## v2.1.0 (2026-12-24)

### Copiloto Gemini opcional (WASM aislado)
- Nuevo binario aislado `zram_ia.wasm` con permiso exclusivo `pide red("generativelanguage.googleapis.com")`; `zram_gobernador.wasm` permanece 100% offline.
- Integración en la WebUI (pestaña **Cronos**) para guardar/borrar la API Key (`0600`), elegir modelo, optimizar manualmente y activar modo **Auto (<70)**.
- Protección de cuota y batería en modo automático: vigilante adaptativo (`60s`/`180s`), cooldown de 45 min, tope de 4 consultas diarias, filtro anti-duplicado, pausa durante partidas activas, bloqueo con batería crítica y respaldo local con **Cronos** sin internet.
- Reglas duras de seguridad en WASM sobre rangos de `uclamp_min`, `prev_bat_d`, `techo_rep` y `zram_idx` según RAM y temperatura real del SoC/batería.

### Caja Negra y mejoras de sistema
- Rotación automática FIFO en SQLite para conservar las últimas 5 partidas.
- Botón **Borrar** (doble toque) en la WebUI vía LuxNet (`limpiar_historial`) sin reiniciar ni corromper SQLite.
- Persistencia OTA de `ia.key`, `ia_modelo.txt` e `ia_auto.txt` en `customize.sh`, y limpieza de `ia_watcher.pid` en `uninstall.sh` y `scripts/instalar-temporal.sh`.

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
