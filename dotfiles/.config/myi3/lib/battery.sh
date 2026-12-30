# shellcheck shell=bash
# shellcheck disable=SC2034  # variables are used by the scripts that source this file
# Battery reading from sysfs. Source after common.sh (SYSFS is overridable for tests).
# battery_read returns 0 if a battery exists and sets B_STATUS B_CAP B_UNIT B_NOW B_FULL B_RATE B_POWER_UW B_ETA.
# When the kernel reports no current_now/power_now, the rate is estimated from the charge history
# (B_ESTIMATED=1 when it is, B_ESTIMATING=1 while there is not enough data yet).
# ac_online returns 0 if a mains supply is online.

rd() {
    local -n _out=$2
    _out=""
    [[ -r $1 ]] && { read -r _out <"$1"; } 2>/dev/null
    return 0
}

_battery_dir() {
    local psdir="${SYSFS:-/sys}/class/power_supply" dir type scope n=0
    if [[ -n ${BATTERY_NAME:-} ]]; then
        [[ -d $psdir/$BATTERY_NAME ]] && echo "$psdir/$BATTERY_NAME"
        return
    fi
    # skip peripheral batteries (scope=Device)
    for dir in "$psdir"/*; do
        rd "$dir/type" type
        [[ $type == Battery ]] || continue
        rd "$dir/scope" scope
        [[ $scope == Device ]] && continue
        if ((n == ${BATTERY_NUMBER:-0})); then
            echo "$dir"
            return
        fi
        n=$((n + 1))
    done
}

ac_online() {
    local dir on
    for dir in "${SYSFS:-/sys}"/class/power_supply/*; do
        rd "$dir/online" on
        [[ $on == 1 ]] && return 0
    done
    return 1
}

# Some batteries give no current_now/power_now. Then the rate is taken from how fast the charge
# changed: every call may add a (time, charge, status) sample to a small history file.
# _battery_estimate_rate NOW STATUS FULL sets B_RATE (stays 0 until there is enough data).
BATTERY_HIST_SAMPLE=20     # seconds between two samples
BATTERY_HIST_KEEP=1800     # seconds of history kept
BATTERY_HIST_WINDOW=900    # seconds of history used for the rate
BATTERY_HIST_MIN_SPAN=120  # seconds needed before an estimate is shown
BATTERY_HIST_MAX_GAP=180   # a longer pause (suspend, bar stopped) starts a new history

_battery_estimate_rate() {
    local now="$1" status="$2" full="${3:-0}" file t ts ch st i first=-1 delta span min_delta
    local -a times=() charges=()
    file="${MYI3_BATTERY_HISTORY:-${XDG_RUNTIME_DIR:-/tmp}/myi3-battery-history}"
    t="${MYI3_EPOCH:-$EPOCHSECONDS}"

    if [[ -r $file ]]; then
        while read -r ts ch st; do
            [[ $ts =~ ^[0-9]+$ && $ch =~ ^[0-9]+$ ]] || continue
            ((ts > t)) && continue
            if [[ $st != "$status" ]] || ((${#times[@]} > 0 && ts - times[-1] > BATTERY_HIST_MAX_GAP)); then
                times=() charges=()
            fi
            times+=("$ts") charges+=("$ch")
        done <"$file"
    fi
    if ((${#times[@]} > 0 && t - times[-1] > BATTERY_HIST_MAX_GAP)); then
        times=() charges=()
    fi
    if ((${#times[@]} == 0 || t - times[-1] >= BATTERY_HIST_SAMPLE)); then
        times+=("$t") charges+=("$now")
    fi

    # keep the recent samples and write them back
    {
        for i in "${!times[@]}"; do
            ((t - times[i] <= BATTERY_HIST_KEEP)) && printf '%s %s %s\n' "${times[i]}" "${charges[i]}" "$status"
        done
    } >"$file.$$" 2>/dev/null
    mv -f "$file.$$" "$file" 2>/dev/null || rm -f "$file.$$" 2>/dev/null

    for i in "${!times[@]}"; do
        ((t - times[i] <= BATTERY_HIST_WINDOW)) && { first=$i; break; }
    done
    ((first >= 0)) || return 0
    span=$((t - times[first]))
    if [[ $status == Discharging ]]; then delta=$((charges[first] - now)); else delta=$((now - charges[first])); fi
    min_delta=1
    [[ $full =~ ^[0-9]+$ ]] && ((full > 400)) && min_delta=$((full / 400))   # 0.25% of the battery
    ((span >= BATTERY_HIST_MIN_SPAN && delta >= min_delta)) && B_RATE=$((delta * 3600 / span))
    return 0
}

battery_read() {
    local bat volt="" secs=0
    B_STATUS="" B_CAP="" B_UNIT="" B_NOW="" B_FULL="" B_RATE=0 B_POWER_UW=0 B_ETA="" B_ESTIMATED=0 B_ESTIMATING=0
    bat=$(_battery_dir)
    [[ -n $bat ]] || return 1

    rd "$bat/status" B_STATUS
    [[ -n $B_STATUS ]] || B_STATUS=Unknown

    # energy_* in µWh with power in µW, or charge_* in µAh with current in µA
    rd "$bat/energy_now" B_NOW
    if [[ $B_NOW =~ ^[0-9]+$ ]]; then
        B_UNIT=energy
    else
        rd "$bat/charge_now" B_NOW
        B_UNIT=charge
    fi
    rd "$bat/${B_UNIT}_full" B_FULL

    rd "$bat/capacity" B_CAP
    if ! [[ $B_CAP =~ ^[0-9]+$ ]]; then
        if [[ $B_NOW =~ ^[0-9]+$ && $B_FULL =~ ^[0-9]+$ ]] && ((B_FULL > 0)); then
            B_CAP=$((B_NOW * 100 / B_FULL))
        else
            B_CAP=""
        fi
    fi
    [[ $B_CAP =~ ^[0-9]+$ ]] && ((B_CAP > 100)) && B_CAP=100

    if [[ $B_UNIT == energy ]]; then
        rd "$bat/power_now" B_RATE
        [[ $B_RATE =~ ^-?[0-9]+$ ]] || B_RATE=0
        ((B_RATE < 0)) && B_RATE=$((-B_RATE))
        B_POWER_UW=$B_RATE
    else
        rd "$bat/current_now" B_RATE
        rd "$bat/voltage_now" volt
        [[ $B_RATE =~ ^-?[0-9]+$ ]] || B_RATE=0
        ((B_RATE < 0)) && B_RATE=$((-B_RATE))
        [[ $volt =~ ^[0-9]+$ ]] && B_POWER_UW=$((B_RATE * volt / 1000000))
    fi

    if ((B_RATE == 0)) && [[ $B_STATUS == Discharging || $B_STATUS == Charging ]] && [[ $B_NOW =~ ^[0-9]+$ ]]; then
        B_ESTIMATING=1
        _battery_estimate_rate "$B_NOW" "$B_STATUS" "$B_FULL"
        if ((B_RATE > 0)); then
            B_ESTIMATED=1 B_ESTIMATING=0
            if [[ $B_UNIT == energy ]]; then
                B_POWER_UW=$B_RATE
            elif [[ $volt =~ ^[0-9]+$ ]]; then
                B_POWER_UW=$((B_RATE * volt / 1000000))
            fi
        fi
    fi

    if ((B_RATE > 0)) && [[ $B_NOW =~ ^[0-9]+$ ]]; then
        case $B_STATUS in
            Discharging) secs=$((B_NOW * 3600 / B_RATE)) ;;
            Charging)
                [[ $B_FULL =~ ^[0-9]+$ ]] && ((B_FULL > B_NOW)) &&
                    secs=$(((B_FULL - B_NOW) * 3600 / B_RATE))
                ;;
        esac
    fi
    ((secs > 0 && secs < 360000)) &&
        printf -v B_ETA '%02d:%02d' "$((secs / 3600))" "$(((secs % 3600) / 60))"
    return 0
}
