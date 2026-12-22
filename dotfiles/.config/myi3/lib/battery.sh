# shellcheck shell=bash
# shellcheck disable=SC2034  # variables are used by the scripts that source this file
# Battery reading from sysfs. Source after common.sh (SYSFS is overridable for tests).
# battery_read returns 0 if a battery exists and sets B_STATUS B_CAP B_UNIT B_NOW B_FULL B_RATE B_POWER_UW B_ETA.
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

battery_read() {
    local bat volt secs=0
    B_STATUS="" B_CAP="" B_UNIT="" B_NOW="" B_FULL="" B_RATE=0 B_POWER_UW=0 B_ETA=""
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
