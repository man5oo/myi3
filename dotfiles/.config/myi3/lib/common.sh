# shellcheck shell=bash
# shellcheck disable=SC2034  # variables are used by the scripts that source this file
# Shared library: `. "${MYI3_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/myi3}/lib/common.sh"`
# Loads palette.conf, the palette it selects (palettes/) and machine.conf. Exit codes: 0 ok, 1 error, 2 usage, 3 missing dependency/file.
# MYI3_LENIENT=1 keeps going without the .conf files (i3lock). DEBUG=1 traces to ~/.cache/myi3/<script>.debug

MYI3_DIR="${MYI3_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/myi3}"
MYI3_NAME="${MYI3_NAME:-${0##*/}}"
MYI3_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/myi3"
MYI3_ROFI_DIR="${MYI3_ROFI_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/rofi}"
MYI3_SCRIPTS="${XDG_CONFIG_HOME:-$HOME/.config}/i3/scripts"
MYI3_BLOCKS="${XDG_CONFIG_HOME:-$HOME/.config}/i3/blocks"

# Config files, in order: palette.conf (selects PALETTE), palettes/$PALETTE.conf, machine.conf.
_myi3_load() {
    if [ -r "$1" ]; then
        # shellcheck source=/dev/null
        . "$1"
    elif [ "${MYI3_LENIENT:-0}" = 1 ]; then
        echo "myi3: missing $1 (continuing)" >&2
    else
        echo "myi3: missing $1" >&2
        exit 3
    fi
}
_myi3_load "$MYI3_DIR/palette.conf"
_myi3_load "$MYI3_DIR/palettes/${PALETTE:-default}.conf"
_myi3_load "$MYI3_DIR/machine.conf"
unset -f _myi3_load

if [ "${DEBUG:-0}" = 1 ]; then
    mkdir -p "$MYI3_CACHE"
    exec 2>>"$MYI3_CACHE/$MYI3_NAME.debug"
    set -x
fi

BTN_LEFT=1 BTN_MIDDLE=2 BTN_RIGHT=3 BTN_UP=4 BTN_DOWN=5

AUDIO_SINK="@DEFAULT_AUDIO_SINK@"
AUDIO_SOURCE="@DEFAULT_AUDIO_SOURCE@"

is_true() {
    case "${1,,}" in 1 | t | true | y | yes | on) return 0 ;; *) return 1 ;; esac
}

log() {
    local f="$MYI3_CACHE/$MYI3_NAME.log" size
    mkdir -p "$MYI3_CACHE"
    size=$(stat -c %s "$f" 2>/dev/null || echo 0)
    [ "$size" -gt 204800 ] && : >"$f"
    printf '%s %s\n' "$(date +%T)" "$*" >>"$f"
}

# notify [-a APP] [-i ICON] [-u URGENCY] [-t STACK_TAG] [-T MS] [-p PERCENT] [--] TITLE [BODY]
# Same tag replaces the previous notification. Uses dunstify, falls back to notify-send.
notify() {
    local app="$MYI3_NAME" icon="" urg="normal" tag="$MYI3_NAME" pct="" ms=""
    while [ $# -gt 0 ]; do
        case "$1" in
            -a) app=$2; shift 2 ;;
            -i) icon=$2; shift 2 ;;
            -u) urg=$2; shift 2 ;;
            -t) tag=$2; shift 2 ;;
            -T) ms=$2; shift 2 ;;
            -p) pct=$2; shift 2 ;;
            --) shift; break ;;
            *) break ;;
        esac
    done
    local title="${1:-}" body="${2:-}"
    local -a args=(-a "$app" -u "$urg" -h "string:x-dunst-stack-tag:$tag")
    [ -n "$icon" ] && args+=(-i "$icon")
    [ -n "$ms" ] && args+=(-t "$ms")
    [ -n "$pct" ] && args+=(-h "int:value:$pct" -h "int:max:100")
    if command -v dunstify >/dev/null 2>&1; then
        dunstify "${args[@]}" "$title" "$body"
    elif command -v notify-send >/dev/null 2>&1; then
        notify-send "${args[@]}" "$title" "$body"
    else
        printf '%s: %s\n' "$title" "$body" >&2
    fi
}

die() {
    local code=1
    [[ "${2:-}" =~ ^[0-9]+$ ]] && code=$2
    notify -u critical -i dialog-error "$MYI3_NAME" "$1"
    log "ERROR: $1"
    exit "$code"
}

require() {
    local c
    for c in "$@"; do
        command -v "$c" >/dev/null 2>&1 || die "missing dependency: $c" 3
    done
}

# rofi_menu THEME PROMPT [rofi args]: entries on stdin, prints the chosen 0-based index.
# THEME is a file in ~/.config/rofi without .rasi; layout lives there.
rofi_menu() {
    local theme="$1" prompt="$2"
    shift 2
    local -a args=(-dmenu -i -no-custom -format i -p "$prompt")
    [ -f "$MYI3_ROFI_DIR/$theme.rasi" ] && args+=(-theme "$MYI3_ROFI_DIR/$theme.rasi")
    rofi "${args[@]}" "$@"
}

# pick THEME PROMPT [rofi args]: like rofi_menu, but prints the index only if one was chosen (fails on Esc).
pick() {
    local out
    out=$(rofi_menu "$@") || return 1
    [[ $out =~ ^[0-9]+$ ]] || return 1
    printf '%s' "$out"
}

# esc_markup TEXT: escape & < > for pango markup (rofi -mesg, notifications).
esc_markup() {
    local s=$1 amp='&amp;' lt='&lt;' gt='&gt;'
    s=${s//&/"$amp"}
    s=${s//</"$lt"}
    printf '%s' "${s//>/"$gt"}"
}

# Signal numbers (pkill -RTMIN+N i3blocks). Must match i3blocks.conf.
declare -A MYI3_SIGNAL=([volume]=10 [microphone]=11 [touchscreen-status]=12 [backlight]=13 [volumes]=14)

signal_bar() {
    local n=${MYI3_SIGNAL[${1:-}]:-}
    [ -n "$n" ] && pkill -RTMIN+"$n" i3blocks 2>/dev/null
    return 0
}

detach() { setsid -f "$@" >/dev/null 2>&1; }

require_terminal() {
    command -v "$TERMINAL" >/dev/null 2>&1 && return 0
    notify -- "$MYI3_NAME" "Terminal not found: $TERMINAL"
    return 1
}

launch_terminal() {
    require_terminal || return 1
    detach "$TERMINAL" -e "$@"
}

# block_out TEXT [SHORT] [COLOR]: an empty colour line would override the bar colour, so skip it.
block_out() {
    printf '%s\n%s\n' "$1" "${2:-$1}"
    [ -n "${3:-}" ] && printf '%s\n' "$3"
    return 0
}

# audio_state TARGET: sets AUDIO_VOL (%) and AUDIO_MUTED (0/1)
audio_state() {
    local out
    AUDIO_VOL="" AUDIO_MUTED=0
    out=$(wpctl get-volume "$1" 2>/dev/null) || return 1
    AUDIO_VOL=$(awk '{printf "%d", $2*100}' <<<"$out")
    case "$out" in *MUTED*) AUDIO_MUTED=1 ;; esac
}

audio_adjust() {
    case "$2" in
        up) wpctl set-volume "$1" "${3}%+" ;;
        down) wpctl set-volume "$1" "${3}%-" ;;
        mute) wpctl set-mute "$1" toggle ;;
        *) return 2 ;;
    esac
}

brightness_adjust() {
    case "$1" in
        up) brightnessctl set "+${2}%" >/dev/null 2>&1 ;;
        down) brightnessctl set "${2}%-" >/dev/null 2>&1 ;;
        *) return 2 ;;
    esac
}

brightness_pct() {
    brightnessctl -m 2>/dev/null | awk -F, '{gsub(/%/, "", $4); print $4; exit}'
}

touch_id() { xinput list --id-only "$TOUCHSCREEN" 2>/dev/null; }

touch_enabled() {
    xinput list-props "$1" 2>/dev/null | grep -q 'Device Enabled.*:[[:space:]]*1'
}

# touch_toggle: prints "enabled" or "disabled"; returns 1 if the device is missing
touch_toggle() {
    local id
    id=$(touch_id)
    [ -n "$id" ] || return 1
    if touch_enabled "$id"; then
        xinput disable "$id" && echo disabled
    else
        xinput enable "$id" && echo enabled
    fi
}
