#!/bin/bash
# Ajusta las opciones de cada entrada btrfs del fstab según SU disco:
#   HDD (rotacional) -> autodefrag
#   SSD/NVMe         -> ssd,discard=async
ROOT="$1"
FSTAB="$ROOT/etc/fstab"
[ -f "$FSTAB" ] || exit 0

# Devuelve 0 si algún nivel (partición, cifrado, disco) es rotacional
is_rotational() {
    lsblk -rsno ROTA "$1" 2>/dev/null | grep -qx '1'
}

# Sustituye las opciones de almacenamiento por el perfil correspondiente al disco.
set_storage_opts() {
    local opts="$1" profile="$2" option key result=""
    local -a options

    IFS=',' read -r -a options <<< "$opts"
    for option in "${options[@]}"; do
        key="${option%%=*}"
        case "$key" in
            autodefrag|ssd|nossd|ssd_spread|discard|nodiscard)
                continue
                ;;
        esac
        [ -n "$option" ] && result="${result:+$result,}$option"
    done

    case "$profile" in
        rotational)
            result="${result:+$result,}autodefrag"
            ;;
        solid-state)
            result="${result:+$result,}ssd,discard=async"
            ;;
    esac

    printf '%s\n' "$result"
}

TMP=$(mktemp)

while IFS= read -r line || [ -n "$line" ]; do
    # Comentarios, líneas vacías y entradas que no son btrfs: se copian igual
    if [[ "$line" =~ ^[[:space:]]*# ]] || ! [[ "$line" =~ [[:space:]]btrfs[[:space:]] ]]; then
        echo "$line" >> "$TMP"
        continue
    fi

    read -r SRC MNT FS OPTS DUMP PASS <<< "$line"

    # Resolver el dispositivo (UUID=, LABEL=, PARTUUID= o ruta /dev/...)
    if [[ "$SRC" == /dev/* ]]; then
        DEV="$SRC"
    else
        DEV=$(findfs "$SRC" 2>/dev/null)
    fi

    # Si no se puede resolver, dejar la línea intacta
    if [ -z "$DEV" ]; then
        echo "$line" >> "$TMP"
        echo "No se pudo resolver $SRC ($MNT): sin cambios"
        continue
    fi

    if is_rotational "$DEV"; then
        NEWOPTS=$(set_storage_opts "$OPTS" rotational)
        echo "$MNT en $DEV: HDD -> autodefrag"
    else
        NEWOPTS=$(set_storage_opts "$OPTS" solid-state)
        echo "$MNT en $DEV: SSD/NVMe -> ssd,discard=async"
    fi

    printf '%s\t%s\t%s\t%s\t%s\t%s\n' \
        "$SRC" "$MNT" "$FS" "$NEWOPTS" "${DUMP:-0}" "${PASS:-0}" >> "$TMP"
done < "$FSTAB"

cat "$TMP" > "$FSTAB"
rm -f "$TMP"
exit 0
