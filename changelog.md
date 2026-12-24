# ZRAM Lux — Historial de cambios

## v1.4.0
- **Modo `Auto` inteligente (CPU / GPU) sin procesos externos ni `dumpsys`:**
  - Detecta sesiones 3D sostenidas leyendo directamente nodos del kernel en el demonio Lux/WASM (doble vía por frecuencia + carga sostenida en MediaTek `ged`, Snapdragon `kgsl` y `devfreq` genérico), evitando falsos positivos en escritorio o video.
  - Sube automáticamente a **Juegos** durante carga 3D sostenida y regresa a **Diario** tras ~18 s de baja carga GPU (< 35%).
- **Modo `Reposo` global por pantalla apagada:**
  - Autodetección multi-dispositivo del nodo de brillo (`/sys/class/backlight/*`, `/sys/class/leds/*backlight*`) dentro del sandbox `pide`.
  - Tras ~9 s con `brightness == 0`, aplica recorte de ahorro profundo (`uclamp 0.00/55.00 bg:20.00`, GPU sin pisos y cero escrituras redundantes a sysfs) y restaura el perfil en ≤ 3 s al encender la pantalla.
- **Térmica y arranque optimizados:**
  - Filtro anti-picos de 6 s para lecturas fugaces de silicio (`75 °C / 83 °C`), manteniendo respuesta inmediata para batería (`42.0 °C / 44.5 °C`) e histéresis N1/N2.
  - Optimización de `detectar_soc()` en `service.sh` usando `read -r` nativo (arranque en caliente de ~8 s a menos de 3 s).
- **WebUI v1.4.0:** selector de 4 modos (`Auto / Ahorro / Diario / Juegos`) e insignia en vivo del perfil efectivo (`auto → diario`, `auto → juegos`, `reposo`).
- **Instaladores actualizados:** perfil por defecto `Auto` en instalación por gestor (`customize.sh`) y espera activa de LuxNet en `instalar-temporal.sh` para root temporal puro.

## v1.3.0
- Gobernador integrado de CPU (EAS `uclamp`) y GPU multi-SoC (`ged/hal`, `kgsl-3d0`, `devfreq`) con freno térmico escalonado e histéresis.
- WebUI con pestañas (`ZRAM` y `CPU / GPU`), instalador dual de 2 pasos por teclas de volumen, soporte OTA (`updateJson`) e instalador standalone `instalar-temporal.sh` para root temporal puro.

## v1.2.0
- Instalador dual por teclas de volumen (`Vol+` root nativo / `Vol−` activación en caliente para root temporal) + soporte `--ahora` en `service.sh`.
- Manifiesto inicial `update.json` para actualizaciones automáticas OTA.

## v1.1.0
- WebUI nativa 100% offline (`webroot/index.html`) para KernelSU / KernelSU-Next / APatch.
- Control y telemetría en vivo mediante protocolo **LuxNet (LXP)** autenticado con token root `0600`.
- Perfiles ZRAM en caliente (`suave`, `equilibrado`, `agresivo`), compactación manual y pausa sin reiniciar.

## v1.0.0
- Lanzamiento inicial universal ARM64 (Android 14+): cálculo dinámico de `disksize`/`mem_limit`, doble capa `LZ4 + ZSTD` con degradación automática y freno por PSI.
