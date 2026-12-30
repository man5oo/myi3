# shellcheck shell=bash
# shellcheck disable=SC2034  # arrays and counters are read by the scripts that source this file
# External volumes (USB disks and phones), shared by i3/blocks/volumes and i3/scripts/volumes.
# Needs lib/common.sh. Test overrides: MYI3_PROC_MOUNTS MYI3_MEDIA_DIR MYI3_GVFS_DIR MYI3_DISK_BY_ID MYI3_UDEV_DATA
#
# volumes_state  sets VOL_MOUNTED (count) and VOL_DETECTED (0/1). Shell built-ins only: the bar runs it every few seconds.
# volumes_list   fills parallel arrays VOL_KIND (disk|mtp) VOL_DEV VOL_NAME VOL_INFO VOL_MP (empty = not mounted) VOL_DISK.
#                Runs lsblk and gio: only for the menu.

shopt -s nullglob

VOLUMES_IGNORE="${VOLUMES_IGNORE:-}"

# volumes_ignored TEXT: true if TEXT contains one of the words in VOLUMES_IGNORE.
volumes_ignored() {
    local -a words
    local w
    read -ra words <<<"$VOLUMES_IGNORE"
    for w in "${words[@]}"; do
        [[ $1 == *"$w"* ]] && return 0
    done
    return 1
}

# _vol_decode TEXT VARNAME: expand %XX escapes (gvfs folder names, gio URIs).
_vol_decode() {
    printf -v "$2" '%b' "${1//%/\\x}"
}

volumes_state() {
    local media=${MYI3_MEDIA_DIR:-/run/media/${USER:-${LOGNAME:-}}}
    local gvfs=${MYI3_GVFS_DIR:-${XDG_RUNTIME_DIR:-/run/user/$UID}/gvfs}
    local byid=${MYI3_DISK_BY_ID:-/dev/disk/by-id}
    local udev=${MYI3_UDEV_DATA:-/run/udev/data}
    local mp f line
    VOL_MOUNTED=0 VOL_DETECTED=0

    # Mounted: udisks mounts under /run/media/USER, phones as mtp: folders in gvfs.
    if [[ -r ${MYI3_PROC_MOUNTS:-/proc/mounts} ]]; then
        while read -r _ mp _; do
            [[ $mp == "$media"/* ]] || continue
            volumes_ignored "${mp##*/}" && continue
            VOL_MOUNTED=$((VOL_MOUNTED + 1))
        done <"${MYI3_PROC_MOUNTS:-/proc/mounts}"
    fi
    for f in "$gvfs"/mtp:*; do
        volumes_ignored "${f##*/}" || VOL_MOUNTED=$((VOL_MOUNTED + 1))
    done
    if ((VOL_MOUNTED > 0)); then
        VOL_DETECTED=1
        return 0
    fi

    # Connected but not mounted: USB disks (by-id links) and phones (udev tags them ID_MTP_DEVICE).
    for f in "$byid"/usb-*; do
        [[ $f == *-part[0-9]* ]] && continue
        volumes_ignored "${f##*/}" && continue
        VOL_DETECTED=1
        return 0
    done
    for f in "$udev"/c189:*; do
        while IFS= read -r line; do
            if [[ $line == E:ID_MTP_DEVICE=1 ]]; then
                VOL_DETECTED=1
                return 0
            fi
        done <"$f"
    done
    return 0
}

# USB or hotplug disks with a filesystem, from `lsblk -P` (rows come disk first, then its partitions).
_volumes_list_disks() {
    local re='^NAME="([^"]*)" TYPE="([^"]*)" LABEL="([^"]*)" SIZE="([^"]*)" FSTYPE="([^"]*)" MOUNTPOINT="([^"]*)" TRAN="([^"]*)" HOTPLUG="([^"]*)" PKNAME="([^"]*)"$'
    local line name type label size fstype mp tran hot pk disk ext=0
    while IFS= read -r line; do
        [[ $line =~ $re ]] || continue
        name=${BASH_REMATCH[1]} type=${BASH_REMATCH[2]} label=${BASH_REMATCH[3]} size=${BASH_REMATCH[4]}
        fstype=${BASH_REMATCH[5]} mp=${BASH_REMATCH[6]} tran=${BASH_REMATCH[7]} hot=${BASH_REMATCH[8]} pk=${BASH_REMATCH[9]}
        if [[ $type == disk ]]; then
            ext=0
            [[ $tran == usb || $hot == 1 ]] && ext=1
        fi
        ((ext)) || continue
        [[ $type == disk || $type == part ]] || continue
        [[ -n $fstype && $size != 0B ]] || continue
        case $fstype in swap | crypto_LUKS | LVM2_member | linux_raid_member) continue ;; esac
        printf -v label '%b' "$label"
        printf -v mp '%b' "$mp"
        volumes_ignored "$name $label" && continue
        disk=${pk:-$name}
        VOL_KIND+=(disk)
        VOL_DEV+=("/dev/$name")
        VOL_NAME+=("${label:-$fstype $name}")
        VOL_INFO+=("$name · $size")
        VOL_MP+=("$mp")
        VOL_DISK+=("/dev/$disk")
    done < <(lsblk -P -o NAME,TYPE,LABEL,SIZE,FSTYPE,MOUNTPOINT,TRAN,HOTPLUG,PKNAME 2>/dev/null)
}

# Phones: mounted ones are the mtp: folders in gvfs, the others come from any mtp:// or gphoto2:// URI in `gio mount -l`.
_volumes_list_mtp() {
    local gvfs=${MYI3_GVFS_DIR:-${XDG_RUNTIME_DIR:-/run/user/$UID}/gvfs}
    local -A names=() mounted=()
    local line name="" uri f host
    while IFS= read -r line; do
        if [[ $line =~ ^[[:space:]]*(Drive|Volume|Mount)\([0-9]+\):[[:space:]]*(.*)$ ]]; then
            name=${BASH_REMATCH[2]%% -> *}
        fi
        if [[ $line =~ ((mtp|gphoto2)://[^[:space:]]+) ]]; then
            _vol_decode "${BASH_REMATCH[1]}" uri
            uri=${uri%/}/
            : "${names[$uri]:=$name}"
        fi
    done < <(gio mount -l 2>/dev/null)

    for f in "$gvfs"/mtp:*; do
        host=${f##*/mtp:host=}
        _vol_decode "$host" host
        uri="mtp://$host/"
        mounted[$uri]=1
        volumes_ignored "${names[$uri]:-} $host" && continue
        VOL_KIND+=(mtp)
        VOL_DEV+=("$uri")
        VOL_NAME+=("${names[$uri]:-$host}")
        VOL_INFO+=("phone")
        VOL_MP+=("$f")
        VOL_DISK+=("")
    done
    for uri in "${!names[@]}"; do
        [[ -n ${mounted[$uri]:-} ]] && continue
        volumes_ignored "${names[$uri]}" && continue
        VOL_KIND+=(mtp)
        VOL_DEV+=("$uri")
        VOL_NAME+=("${names[$uri]:-$uri}")
        VOL_INFO+=("phone")
        VOL_MP+=("")
        VOL_DISK+=("")
    done
}

volumes_list() {
    VOL_KIND=() VOL_DEV=() VOL_NAME=() VOL_INFO=() VOL_MP=() VOL_DISK=()
    _volumes_list_disks
    _volumes_list_mtp
}
