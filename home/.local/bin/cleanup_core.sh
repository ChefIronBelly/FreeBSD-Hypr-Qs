#!/bin/sh

SEARCH_DIR="/home"
ACTION="list"

usage() {
    printf "Usage: %s [options]\n" "$0"
    printf "\nOptions:\n"
    printf "  -r, --remove    Display files and then delete them (with confirmation)\n"
    printf "  -h, --help      Display this help message\n"
    printf "\nDefault behavior: Lists core files without removing them\n"
}

for arg in "$@"; do
    case "$arg" in
        -r|--remove)
            ACTION="remove"
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf "Unknown option: %s\n" "$arg" >&2
            usage >&2
            exit 1
            ;;
    esac
done

TMP_LIST=$(mktemp "${TMPDIR:-/tmp}/corefiles.XXXXXX") || exit 1
trap 'rm -f "$TMP_LIST"' EXIT INT TERM HUP

find "$SEARCH_DIR" -type f -name "*.core" >"$TMP_LIST"

if [ ! -s "$TMP_LIST" ]; then
    printf "No core files found in %s\n" "$SEARCH_DIR"
    exit 0
fi

printf "Core files found in %s:\n" "$SEARCH_DIR"
printf '%s\n' "------------------------------------------"
cat "$TMP_LIST"
printf '%s\n' "------------------------------------------"

if [ "$ACTION" = "remove" ]; then
    printf "\nWARNING: You have selected to REMOVE these files.\n"
    printf "Are you sure you want to proceed? (y/N): "
    IFS= read -r confirm

    case "$confirm" in
        [yY][eE][sS]|[yY])
            printf "\nDeleting core files...\n"
            tr '\n' '\0' <"$TMP_LIST" | xargs -0 rm -v --
            printf "\nDone.\n"
            ;;
        *)
            printf "\nOperation cancelled. No files were removed.\n"
            exit 0
            ;;
    esac
fi
