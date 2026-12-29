#!/bin/bash
# Actualiza el sistema recién instalado dentro del chroot de Calamares.
# NUNCA debe romper la instalación: ante cualquier fallo sale con 0.

ROOT="$1"

if [ -z "$ROOT" ] || [ ! -d "$ROOT/etc/apt" ]; then
    echo "update-system: ROOT inválido ('$ROOT'), omitiendo"
    exit 0
fi

# Sin resolver el host de conectividad de KebianOS no hay nada que actualizar
if ! getent hosts ping.kebianos.com >/dev/null 2>&1; then
    echo "update-system: sin conexión, omitiendo actualización"
    exit 0
fi

RESOLV="$ROOT/etc/resolv.conf"
RESOLV_BAK=""
RESOLV_TMP=""
POLICY="$ROOT/usr/sbin/policy-rc.d"
HAD_RESOLV=0
INSTALLED_RESOLV=0
MADE_POLICY=0

cleanup() {
    [ "$MADE_POLICY" = 1 ] && rm -f -- "$POLICY"
    [ -n "$RESOLV_TMP" ] && rm -f -- "$RESOLV_TMP"
    [ "$INSTALLED_RESOLV" = 1 ] && rm -f -- "$RESOLV"
    if [ "$HAD_RESOLV" = 1 ]; then
        mv -f -- "$RESOLV_BAK" "$RESOLV"
    fi
}
trap cleanup EXIT

# Prepara el DNS en un temporal para no reemplazar el archivo original si falla la copia.
RESOLV_TMP=$(mktemp "$ROOT/etc/.resolv.conf.kebian.XXXXXX") || {
    echo "update-system: no se pudo crear un temporal para resolv.conf, omitiendo"
    exit 0
}
if ! cp -L /etc/resolv.conf "$RESOLV_TMP"; then
    echo "update-system: no se pudo copiar resolv.conf, omitiendo"
    exit 0
fi
chmod 644 "$RESOLV_TMP"

# Guarda el archivo original con un nombre único, incluso si es un symlink roto.
if [ -e "$RESOLV" ] || [ -L "$RESOLV" ]; then
    RESOLV_BAK=$(mktemp "$ROOT/etc/.resolv.conf.kebian-backup.XXXXXX") || {
        echo "update-system: no se pudo respaldar resolv.conf, omitiendo"
        exit 0
    }
    rm -f -- "$RESOLV_BAK"
    if ! mv -- "$RESOLV" "$RESOLV_BAK"; then
        echo "update-system: no se pudo mover resolv.conf, omitiendo"
        exit 0
    fi
    HAD_RESOLV=1
fi
if ! mv -- "$RESOLV_TMP" "$RESOLV"; then
    echo "update-system: no se pudo instalar el resolv.conf temporal, omitiendo"
    exit 0
fi
RESOLV_TMP=""
INSTALLED_RESOLV=1

# Evitar que apt intente arrancar/reiniciar servicios dentro del chroot
if [ ! -e "$POLICY" ]; then
    printf '#!/bin/sh\nexit 101\n' > "$POLICY"
    chmod +x "$POLICY"
    MADE_POLICY=1
fi

export DEBIAN_FRONTEND=noninteractive
APT_OPTS=(-y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)

echo "update-system: apt-get update"
if ! chroot "$ROOT" apt-get update; then
    echo "update-system: apt-get update falló, omitiendo"
    exit 0
fi

echo "update-system: apt-get dist-upgrade"
chroot "$ROOT" apt-get "${APT_OPTS[@]}" dist-upgrade \
    || echo "update-system: dist-upgrade terminó con errores (la instalación continúa)"

chroot "$ROOT" apt-get clean

exit 0
