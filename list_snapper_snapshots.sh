#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

CONFIG_DIR=/etc/snapper/configs
HEADER_LINE="=========================================================================================================================================="

trim() {
    local s="$1"
    s="${s#${s%%[![:space:]]*}}"
    s="${s%${s##*[![:space:]]}}"
    printf '%s' "$s"
}

looks_like_date() {
    local s="$1"
    if [[ "$s" =~ [0-9]{4} ]] || [[ "$s" =~ ^[A-ZÄÖÜ][a-zäöüß]+ ]] || [[ "$s" =~ ^[A-Z][a-z]+ ]]; then
        return 0
    fi
    return 1
}

human_readable() {
    awk -v bytes="$1" 'BEGIN {
        if (bytes >= 1099511627776) { printf "%.2f TiB", bytes / 1099511627776 }
        else if (bytes >= 1073741824) { printf "%.2f GiB", bytes / 1073741824 }
        else if (bytes >= 1048576) { printf "%.2f MiB", bytes / 1048576 }
        else if (bytes >= 1024) { printf "%.2f KiB", bytes / 1024 }
        else { printf "%.0f B", bytes }
    }'
}

exclusive_bytes() {
    local size="$1"
    awk -v s="$size" 'BEGIN {
        gsub(/^[ \t]+|[ \t]+$/, "", s)
        if (s == "-" || s == "") { print 0; exit }
        if (match(s, /^([0-9]+(\.[0-9]+)?)(KiB|MiB|GiB|TiB|B)?$/, a)) {
            value = a[1]
            unit = a[3]
            if (unit == "KiB") { print int(value * 1024 + 0.5) }
            else if (unit == "MiB") { print int(value * 1024 * 1024 + 0.5) }
            else if (unit == "GiB") { print int(value * 1024 * 1024 * 1024 + 0.5) }
            else if (unit == "TiB") { print int(value * 1024 * 1024 * 1024 * 1024 + 0.5) }
            else { print int(value + 0.5) }
        } else {
            print 0
        }
    }'
}

if ! compgen -G "$CONFIG_DIR/*" >/dev/null; then
    echo "No Snapper configurations found."
    exit 1
fi

echo
echo "$HEADER_LINE"
printf "  %-10s %-6s  %-8s  %-30s  %-10s  %s\n" "CONFIG" "SNAP" "TYPE" "DATE" "EXCLUSIVE" "DESCRIPTION"
echo "$HEADER_LINE"

for cfg_path in "$CONFIG_DIR"/*; do
    [ -r "$cfg_path" ] || continue
    CONFIG=$(basename "$cfg_path")

    MOUNTPOINT=$(snapper -c "$CONFIG" get-config 2>/dev/null | awk -F'=' '/^SUBVOLUME=/ { gsub(/"/, "", $2); print $2; exit }')
    MOUNTPOINT=${MOUNTPOINT:-/}
    SNAPSHOTDIR="$MOUNTPOINT/.snapshots"

    echo
    echo ">>> Configuration: $CONFIG (Mountpoint: $MOUNTPOINT)"
    echo

    total_bytes=0

    while IFS='|' read -r NUMBER TYPE PRE DATE USER CLEANUP DESCRIPTION; do
        NUMBER=$(trim "$NUMBER")
        TYPE=$(trim "$TYPE")
        PRE=$(trim "$PRE")
        DATE=$(trim "$DATE")
        USER=$(trim "$USER")
        CLEANUP=$(trim "$CLEANUP")
        DESCRIPTION=$(trim "$DESCRIPTION")
        while [[ "$DESCRIPTION" == *'|' ]]; do
            DESCRIPTION="${DESCRIPTION%|}"
            DESCRIPTION=$(trim "$DESCRIPTION")
        done

        if ! [[ "$NUMBER" =~ ^[0-9]+$ ]]; then
            continue
        fi

        if [[ -n "$DATE" && -z "$DESCRIPTION" && -z "$USER" && -z "$CLEANUP" ]] && ! looks_like_date "$DATE"; then
            DESCRIPTION="$DATE"
            DATE=""
        fi

        if [[ -z "$DATE" && -z "$DESCRIPTION" && -n "$USER" ]]; then
            DESCRIPTION="$USER"
            USER=""
        fi

        if [[ -z "$DATE" && -z "$DESCRIPTION" && -n "$PRE" ]]; then
            DESCRIPTION="$PRE"
            PRE=""
        fi

        if [[ -z "$DATE" && -n "$PRE" ]] && ! looks_like_date "$PRE"; then
            DESCRIPTION="$PRE${DESCRIPTION:+ | $DESCRIPTION}"
            PRE=""
        fi

        SNAPSHOT_PATH="$SNAPSHOTDIR/$NUMBER/snapshot"
        if [ -d "$SNAPSHOT_PATH" ]; then
            EXCLUSIVE=$(btrfs filesystem du -s --human-readable "$SNAPSHOT_PATH" 2>/dev/null | tail -n1 | awk '{print $2}')
            if [ -z "$EXCLUSIVE" ]; then
                EXCLUSIVE=$(btrfs filesystem du -s --human-readable "$SNAPSHOT_PATH" 2>/dev/null | tail -n1 | awk '{print $1}')
            fi
            [ -z "$EXCLUSIVE" ] && EXCLUSIVE="-"
            bytes=$(exclusive_bytes "$EXCLUSIVE")
            printf "debug: SNAPSHOT_PATH='$SNAPSHOT_PATH', EXCLUSIVE='$EXCLUSIVE', bytes='$bytes'\n" >&2
        else
            EXCLUSIVE="-"
            bytes=0
        fi

        total_bytes=$(( total_bytes + bytes ))

        if [[ "$DATE" =~ [A-Z][a-z]+[[:space:]][0-9]+[[:space:]][A-Z][a-z]+[[:space:]][0-9]{4} ]]; then
            DATE=$(date -d "$DATE" "+%a %d %b %Y %H:%M:%S" 2>/dev/null || echo "$DATE")
        fi

        printf "  %-10s %-6s  %-8s  %-30s  %-10s  %s\n" "$CONFIG" "$NUMBER" "$TYPE" "$DATE" "$EXCLUSIVE" "$DESCRIPTION"
    done < <(snapper -c "$CONFIG" list 2>/dev/null)

    echo
    printf "    %-46s " "Total exclusive size:"
    echo "$(human_readable "$total_bytes")"
done

echo
echo "$HEADER_LINE"
echo
printf "Created: %s\n" "$(date '+%Y-%m-%d %H:%M:%S')"
echo
