#!/bin/sh
# Usage: apply-theme.sh <theme_name> <bg> <surface> <border> <fg> <accent>

THEME="$1"
BG="$2"
SURFACE="$3"
BORDER="$4"
FG="$5"
ACCENT="$6"

# Strip '#' for Hyprland rgb() syntax
HYPR_ACCENT="${ACCENT#\#}"
HYPR_BORDER="${BORDER#\#}"

# 1. Live-update Hyprland window borders (no reload required)
if command -v hyprctl >/dev/null 2>&1; then
    hyprctl keyword general:col.active_border "rgb($HYPR_ACCENT)" >/dev/null 2>&1
    hyprctl keyword general:col.inactive_border "rgb($HYPR_BORDER)" >/dev/null 2>&1
fi

# 2. Write a shared color file for terminals/apps (e.g., foot or Xresources)
THEME_DIR="$HOME/.config/quickshell/qs-layout-test/generated"
mkdir -p "$THEME_DIR"

cat <<EOF > "$THEME_DIR/colors.ini"
[colors]
background=${BG#\#}
foreground=${FG#\#}
selection-background=${SURFACE#\#}
selection-foreground=${FG#\#}
EOF

# 3. Save active theme name for any external status scripts
echo "$THEME" > "$THEME_DIR/current_theme"
