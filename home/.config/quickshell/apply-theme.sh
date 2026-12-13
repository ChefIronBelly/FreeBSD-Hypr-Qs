#!/bin/sh
THEME="${1:-nord}"

case "$THEME" in
    tokyoNight|tokyonight)
        BG="1a1b26"
        SURFACE="24283b"
        ELEVATED="2f3549"
        BORDER="414868"
        FG="c0caf5"
        BRIGHT="c0caf5"
        MUTED="7aa2f7"
        ACCENT="bb9af7"
        ALERT="f7768e"
        WARN="e0af68"
        GREEN="9ece6a"
        MAGENTA="bb9af7"
        CYAN="7dcfff"
        ;;
    gruvbox)
        BG="282828"
        SURFACE="3c3836"
        ELEVATED="504945"
        BORDER="665c54"
        FG="ebdbb2"
        BRIGHT="fbf1c7"
        MUTED="fe8019"
        ACCENT="fabd2f"
        ALERT="fb4934"
        WARN="fe8019"
        GREEN="b8bb26"
        MAGENTA="d3869b"
        CYAN="8ec07c"
        ;;
    *)
        # nord (default)
        BG="2E3440"
        SURFACE="3B4252"
        ELEVATED="434C5E"
        BORDER="4C566A"
        FG="D8DEE9"
        BRIGHT="ECEFF4"
        MUTED="81A1C1"
        ACCENT="88C0D0"
        ALERT="BF616A"
        WARN="EBCB8B"
        GREEN="A3BE8C"
        MAGENTA="B48EAD"
        CYAN="8FBCBB"
        ;;
esac

# 1. Write Hyprland Lua theme module & reload config
mkdir -p "$HOME/.config/hypr"
TMP_LUA="$HOME/.config/hypr/theme_colors.lua.tmp.$$"
cat > "$TMP_LUA" <<EOF
return {
    accent = "$ACCENT",
    accent_alt = "$MUTED",
    overlay = "$BORDER",
    bg = "$BG",
}
EOF
mv -f "$TMP_LUA" "$HOME/.config/hypr/theme_colors.lua"

if command -v hyprctl >/dev/null 2>&1; then
    if [ -z "$HYPRLAND_INSTANCE_SIGNATURE" ] && [ -n "$XDG_RUNTIME_DIR" ]; then
        HYPRLAND_INSTANCE_SIGNATURE=$(ls -1t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null | head -n 1)
        export HYPRLAND_INSTANCE_SIGNATURE
    fi
    hyprctl reload >/dev/null 2>&1
fi

# 2. Write foot theme.ini atomically
mkdir -p "$HOME/.config/foot"
TMP_INI="$HOME/.config/foot/theme.ini.tmp.$$"
cat > "$TMP_INI" <<EOF
[colors-dark]
alpha=0.95
background=$BG
foreground=$BRIGHT
cursor=$BG $ACCENT

regular0=$SURFACE
regular1=$ALERT
regular2=$GREEN
regular3=$WARN
regular4=$MUTED
regular5=$MAGENTA
regular6=$ACCENT
regular7=$FG

bright0=$BORDER
bright1=$ALERT
bright2=$GREEN
bright3=$WARN
bright4=$MUTED
bright5=$MAGENTA
bright6=$CYAN
bright7=$BRIGHT

selection-foreground=$BRIGHT
selection-background=$ELEVATED
urls=$ACCENT
EOF
mv -f "$TMP_INI" "$HOME/.config/foot/theme.ini"

# 3. Live-repaint open foot windows via OSC escape sequences
OSC_SEQ=$(printf '\033]10;#%s\007\033]11;#%s\007\033]12;#%s\007\033]17;#%s\007\033]19;#%s\007\033]4;0;#%s\007\033]4;1;#%s\007\033]4;2;#%s\007\033]4;3;#%s\007\033]4;4;#%s\007\033]4;5;#%s\007\033]4;6;#%s\007\033]4;7;#%s\007\033]4;8;#%s\007\033]4;9;#%s\007\033]4;10;#%s\007\033]4;11;#%s\007\033]4;12;#%s\007\033]4;13;#%s\007\033]4;14;#%s\007\033]4;15;#%s\007' \
    "$BRIGHT" "$BG" "$ACCENT" "$ELEVATED" "$BRIGHT" \
    "$SURFACE" "$ALERT" "$GREEN" "$WARN" "$MUTED" "$MAGENTA" "$ACCENT" "$FG" \
    "$BORDER" "$ALERT" "$GREEN" "$WARN" "$MUTED" "$MAGENTA" "$CYAN" "$BRIGHT")

for tty in /dev/pts/[0-9]*; do
    [ -w "$tty" ] && printf '%s' "$OSC_SEQ" > "$tty" 2>/dev/null
done

# 4. Write mako config atomically (preserving custom layout & OSD overrides) & reload
mkdir -p "$HOME/.config/mako"
TMP_MAKO="$HOME/.config/mako/config.tmp.$$"
cat > "$TMP_MAKO" <<EOF
# Appearance & Typography
font=JetBrainsMono Nerd Font 10
background-color=#${BG}
text-color=#${FG}
border-color=#${ACCENT}
border-size=2
border-radius=6
progress-color=over #${SURFACE}

# Layout & Timing
anchor=top-right
layer=overlay
margin=12
padding=10,14
width=340
height=110
default-timeout=4000
ignore-timeout=0
icons=1
max-icon-size=48

# Format
format=<b>%s</b>\n%b

# Urgency Overrides
[urgency=low]
border-color=#${BORDER}
text-color=#${FG}
default-timeout=2500

[urgency=normal]
border-color=#${ACCENT}

[urgency=high]
border-color=#${ALERT}
text-color=#${BRIGHT}
default-timeout=0

# Compact OSD style for volume/brightness notifications
[app-name=notify-send]
border-color=#${MUTED}
default-timeout=1200
EOF
mv -f "$TMP_MAKO" "$HOME/.config/mako/config"

if command -v makoctl >/dev/null 2>&1; then
    makoctl reload >/dev/null 2>&1
fi
