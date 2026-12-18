#!/bin/sh
### run from doas -s

set -eu

POOL_NAME="usb_da0"
ALTROOT="/mnt/da0"
INSPECT_DIR="/mnt/usb_root_inspect"
DEV_PART="/dev/da0p3"
DRY_RUN=0
CLEANED_UP=0
ROOT_RESTORED=0
POOL_IMPORTED=0

usage() {
    echo "Usage: $0 [-n|--dry-run] [-h|--help]" >&2
    exit 1
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        -n|--dry-run)
            DRY_RUN=1
            shift
            ;;
        -h|--help)
            usage
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage
            ;;
    esac
done

# Warm up doas once for live non-root runs; skip when already root (e.g. doas -s).
if [ "$DRY_RUN" -eq 0 ] && [ "$(id -u)" -ne 0 ]; then
    doas true
fi

priv() {
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[dry-run] doas'
        for arg in "$@"; do
            printf ' %s' "$arg"
        done
        printf '\n'
        return 0
    fi
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    else
        doas "$@"
    fi
}

cleanup_empty_dirs() {
    for d in "${ALTROOT}/mnt/usb_root_inspect" "${ALTROOT}/mnt" "$ALTROOT" "$INSPECT_DIR" "/mnt/da0"; do
        if [ "$DRY_RUN" -eq 1 ]; then
            echo "[dry-run] [ -d \"$d\" ] && doas rmdir \"$d\""
        else
            [ -d "$d" ] && priv rm -r "$d" 2>/dev/null || true
        fi
    done
}

is_mounted() {
    ds="$1"
    [ "$(zfs get -H -o value mounted "$ds" 2>/dev/null || true)" = "yes" ]
}

teardown() {
    rc=$?
    [ "$CLEANED_UP" -eq 1 ] && return "$rc"
    CLEANED_UP=1

    if [ "$DRY_RUN" -eq 1 ]; then
        echo "[dry-run] cd \"$HOME\""
    else
        cd "$HOME" 2>/dev/null || true
    fi

    if [ "$ROOT_RESTORED" -eq 1 ]; then
        priv zfs unmount "${POOL_NAME}/ROOT/default" 2>/dev/null || true
        priv zfs set mountpoint=/ "${POOL_NAME}/ROOT/default" 2>/dev/null || true
        priv zfs set canmount=noauto "${POOL_NAME}/ROOT/default" 2>/dev/null || true
    fi

    for ds in \
        "${POOL_NAME}/var/audit" "${POOL_NAME}/var/crash" "${POOL_NAME}/var/log" \
        "${POOL_NAME}/var/mail" "${POOL_NAME}/var/tmp" "${POOL_NAME}/var" \
        "${POOL_NAME}/usr/ports" "${POOL_NAME}/usr/src" "${POOL_NAME}/usr" \
        "${POOL_NAME}/tmp" "${POOL_NAME}/home"
    do
        priv zfs unmount "$ds" 2>/dev/null || true
    done

    if [ "$ROOT_RESTORED" -eq 0 ]; then
        priv zfs unmount "${POOL_NAME}/ROOT/default" 2>/dev/null || true
    fi

    if [ "$POOL_IMPORTED" -eq 1 ] || zpool status "$POOL_NAME" >/dev/null 2>&1; then
        if [ "$DRY_RUN" -eq 1 ]; then
            priv zpool export "$POOL_NAME"
        else
            if ! priv zpool export "$POOL_NAME"; then
                echo "[warn] Normal export busy; checking ${ALTROOT} mounts and retrying force export..." >&2
                mount | grep "$ALTROOT" || true
                priv zpool export -f "$POOL_NAME" 2>/dev/null || true
            fi
        fi
    fi

    cleanup_empty_dirs
    return "$rc"
}

trap 'teardown' EXIT INT TERM HUP

detect_pool_id() {
    dev="${1:-/dev/da0p3}"
    base_dev="${dev#/dev/}"
    pool_label="${POOL_NAME:-usb_da0}"
    fallback_id="${USB_POOL_ID:-14567997943010426513}"
    out=""
    id=""

    if zpool status "$pool_label" >/dev/null 2>&1; then
        id="$(zpool get -H -o value guid "$pool_label" 2>/dev/null || true)"
        if [ -n "$id" ]; then
            printf '%s\n' "$id"
            return 0
        fi
    fi

    for scan_dir in /dev /dev/gpt; do
        [ -d "$scan_dir" ] || continue
        out="$(priv zpool import -d "$scan_dir" 2>&1)" || {
            printf '%s\n' "$out" >&2
            continue
        }

        id="$(printf '%s\n' "$out" | awk -v target="$base_dev" -v want_pool="$pool_label" '
            /^[[:space:]]*pool:[[:space:]]*/ {
                pool = $2
                id = ""
                matched = (pool == want_pool)
                next
            }
            /^[[:space:]]*id:[[:space:]]*/ {
                id = $2
                next
            }
            $0 ~ ("(^|[[:space:]])(gpt/)?(daemonarchy-zfs|" target ")([[:space:]]|$)") {
                matched = 1
            }
            /^[[:space:]]*$/ {
                if (matched && id != "") {
                    print id
                    exit
                }
                pool = ""
                id = ""
                matched = 0
            }
            END {
                if (matched && id != "") {
                    print id
                }
            }
        ')"

        if [ -n "$id" ]; then
            printf '%s\n' "$id"
            return 0
        fi
    done

    if [ -n "$fallback_id" ]; then
        printf '%s\n' "$fallback_id"
        return 0
    fi

    return 1
}

[ "$DRY_RUN" -eq 1 ] && echo "[status] Dry-run enabled: no zpool/zfs mutations or directory changes will run."

echo "[status] Checking GEOM disk and GPT labels for da0..."
geom disk list da0
gpart show -l da0

POOL_ID=""
if detected="$(detect_pool_id "$DEV_PART" 2>&1)"; then
    POOL_ID="$(printf '%s\n' "$detected" | tr -d '\r' | awk '/^[0-9]+$/ { print $1; exit }')"
fi

if [ -z "$POOL_ID" ]; then
    [ -n "${detected:-}" ] && printf '%s\n' "$detected" >&2
    echo "Error: could not detect ZFS pool ID on ${DEV_PART}." >&2
    exit 1
fi

echo "[status] Importing ${POOL_NAME} (detected id ${POOL_ID} from ${DEV_PART}) with altroot ${ALTROOT}..."
priv mkdir -p "$ALTROOT"
if [ "$DRY_RUN" -eq 1 ]; then
    priv zpool import -d /dev -R "$ALTROOT" "$POOL_ID" "$POOL_NAME"
    POOL_IMPORTED=1
else
    if ! zpool status "$POOL_NAME" >/dev/null 2>&1; then
        priv zpool import -d /dev -R "$ALTROOT" "$POOL_ID" "$POOL_NAME" || \
            priv zpool import -f -d /dev -R "$ALTROOT" "$POOL_ID" "$POOL_NAME"
    fi
    POOL_IMPORTED=1
fi

echo "[status] Datasets on ${POOL_NAME}:"
if zpool status "$POOL_NAME" >/dev/null 2>&1; then
    zfs list -r -o name,used,avail,canmount,mounted,mountpoint "$POOL_NAME"
elif [ "$DRY_RUN" -eq 1 ]; then
    echo "[dry-run] zfs list -r -o name,used,avail,canmount,mounted,mountpoint ${POOL_NAME}"
fi

printf "Mount [/] or [/home] from %s? [root/home]: " "$POOL_NAME"
read -r choice

case "$choice" in
    /|root|ROOT|default)
        TARGET_DS="${POOL_NAME}/ROOT/default"
        echo "[status] Preparing root dataset ${TARGET_DS}..."
        priv mkdir -p "$INSPECT_DIR"
        priv zfs set canmount=on "$TARGET_DS"
        priv zfs set mountpoint="$INSPECT_DIR" "$TARGET_DS"
        if [ "$DRY_RUN" -eq 1 ] || ! is_mounted "$TARGET_DS"; then
            priv zfs mount "$TARGET_DS"
        fi
        ROOT_RESTORED=1
        MOUNT_ECHO="$INSPECT_DIR (via ${ALTROOT}/mnt/usb_root_inspect if altroot-prefixed)"
        ;;
    /home|home)
        TARGET_DS="${POOL_NAME}/home"
        echo "[status] Mounting ${TARGET_DS}..."
        if [ "$DRY_RUN" -eq 1 ] || ! is_mounted "$TARGET_DS"; then
            priv zfs mount "$TARGET_DS"
        fi
        MOUNT_ECHO="${ALTROOT}/home"
        ;;
    *)
        echo "Unrecognized choice '$choice'. Enter '/' (or 'root') or '/home'." >&2
        exit 1
        ;;
esac

echo "[mounted] ${TARGET_DS} -> ${MOUNT_ECHO}"
echo "Type 'close' when done to unmount, export ${POOL_NAME}, and remove empty temp dirs:"

while :; do
    printf "> "
    IFS= read -r reply || exit 1
    case "$reply" in
        close)
            break
            ;;
        *)
            echo "Still open. Type 'close' to export ${POOL_NAME} and clean up."
            ;;
    esac
done

teardown
echo "[done] ${POOL_NAME} exported and temp mount dirs cleaned."
