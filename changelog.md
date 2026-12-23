# ZRAM Lux — Historial de cambios

## v1.2.0
- **Instalador dual por teclas de volumen (`customize.sh`):**
  - **Volumen +** *(por defecto tras 15 s)*: instalación estándar para root nativo/permanente (se activa al reiniciar).
  - **Volumen −**: activación inmediata en caliente para dispositivos con root temporal (sin reiniciar) + lanzador rápido `/data/local/tmp/zram-lux-activar.sh`.
- **Actualizaciones OTA (`updateJson`):** soporte nativo para actualizaciones automáticas desde KernelSU, KernelSU-Next, APatch y Magisk.
- Soporte `--ahora` en `service.sh` para reinicio limpio del gobernador sin congelar el dispositivo.

## v1.1.0
- WebUI nativa 100% offline (`webroot/index.html`) para KernelSU / KernelSU-Next / APatch.
- Control y telemetría en vivo mediante protocolo **LuxNet (LXP)** autenticado con token root `0600`.
- Perfiles en caliente (`suave`, `equilibrado`, `agresivo`), compactación manual y pausa sin reiniciar.

## v1.0.0
- Lanzamiento inicial universal ARM64 (Android 14+): cálculo dinámico de `disksize`/`mem_limit`, doble capa `LZ4 + ZSTD` con degradación automática y freno por PSI.
