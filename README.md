# calamares-settings-kebianos

Este repositorio contiene la configuración de **Calamares para KebianOS** y los scripts auxiliares que utiliza el instalador. No contiene el motor Calamares; el paquete Debian depende de `calamares`.

## Comportamiento de instalación

- El instalador ofrece BTRFS como sistema de archivos predeterminado y ext4 como alternativa.
- Para BTRFS configura `defaults,noatime,compress=zstd:4`; la instalación permite elegir opciones de swap.
- Después de crear el `fstab`, el script `kebian-autodefrag.sh` añade `autodefrag` en discos rotacionales o `ssd,discard=async` en SSD/NVMe a las entradas BTRFS detectadas.
- Si hay conexión, `update-system.sh` ejecuta `apt-get update` y `apt-get dist-upgrade` dentro del sistema instalado antes de terminar. Puede alargar la instalación; los errores de red/actualización se registran y no detienen el instalador.

La selección de sistema de archivos, opciones y secuencia del instalador se define bajo `etc/calamares/`. Revisa esos archivos junto con los scripts de `usr/bin/` al cambiar el comportamiento.

## Compilar

En Debian con las herramientas de empaquetado instaladas:

```sh
make build
make simulated
```

`make build` genera el paquete `.deb`; `make simulated` muestra una simulación de su instalación. `make install` instala el paquete localmente y requiere `sudo`, por lo que modifica el sistema donde se ejecuta.

## Alcance

Usa este paquete con una imagen KebianOS compatible. El flujo y los módulos se apoyan en Calamares y en las herramientas disponibles en Debian 13; no se garantiza que funcionen sin cambios en otras distribuciones.
