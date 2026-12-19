#!/bin/sh
set -eu

# Default to the directory where this script lives, or pass a directory as $1
script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
target_dir=${1:-$script_dir}
self_name=$(basename -- "$0")

for file in "$target_dir"/*.sh; do
    [ -e "$file" ] || continue
    [ -f "$file" ] || continue

    case "$(basename -- "$file")" in
        "$self_name") continue ;;
    esac

    # Skip plugins/Mason so headless retab is instant and never aborts installs
    nvim -n --headless --noplugin -c 'retab' -c 'wq' -- "$file"
done
