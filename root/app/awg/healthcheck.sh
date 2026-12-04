#!/bin/sh

STATE_DIR=/run/awg-monitor
CONF_PATH=/etc/amnezia/amneziawg
INTERFACE=awg0
active_config="$CONF_PATH/$INTERFACE.conf"
probe_hosts=${AWG_PROBE_HOSTS:-1.1.1.1 8.8.8.8}

mkdir -p "$STATE_DIR" "$CONF_PATH" || exit 1
exec 9>"$STATE_DIR/lock"
flock -w 2 9 || exit 1

tunnel_healthy() {
    ip -4 addr show dev "$INTERFACE" up 2>/dev/null | grep -q 'inet ' || return 1
    for host in $probe_hosts; do
        if ip -4 route get "$host" 2>/dev/null |
            grep -q " dev $INTERFACE " &&
            ping -I "$INTERFACE" -c 1 -W 2 "$host" >/dev/null 2>&1; then
            return 0
        fi
    done
    return 1
}

# One candidate per check keeps retries bounded and sees new files immediately.
previous=$(cat "$STATE_DIR/last-config" 2>/dev/null)
if [ -f "$active_config" ]; then
    if [ ! -f "$previous" ]; then
        log -w "Active AWG configuration was removed: $previous."
    elif ! cmp -s "$previous" "$active_config"; then
        log -w "Active AWG configuration changed: $previous."
    elif tunnel_healthy; then
        exit 0
    else
        log -w "AWG traffic probe failed with $previous."
    fi
fi

if [ -z "$previous" ] && [ -f /config/awg0.conf ]; then
    candidate=/config/awg0.conf
else
    candidate=$(find /config -type f -name '*.conf' | LC_ALL=C sort |
        LAST_CONFIG="$previous" LC_ALL=C awk '
            NR == 1 { first = $0 }
            ($0 > ENVIRON["LAST_CONFIG"]) { print; next_found = 1; exit }
            END { if (!next_found && NR) print first }
        ')
fi

if [ -f "$active_config" ]; then
    /bin/sh /app/awg/tunnel.sh "$INTERFACE" DOWN 9>&- || exit 1
    rm -f "$active_config" || exit 1
fi

if [ -z "$candidate" ]; then
    log -w "No AWG configuration found in /config."
    exit 1
fi

umask 077
cp "$candidate" "$active_config" || exit 1
printf '%s\n' "$candidate" > "$STATE_DIR/last-config" || exit 1
if [ -n "$previous" ]; then
    log -i "Switching AWG configuration from $previous to $candidate."
else
    log -i "Starting AWG with $candidate."
fi
# The userspace tunnel daemon must not inherit the health-check lock.
if ! /bin/sh /app/awg/tunnel.sh "$INTERFACE" UP 9>&-; then
    exit 1
fi

if [ "$1" = init ]; then
    exit 0
fi
if tunnel_healthy; then
    log -i "AWG traffic probe passed with $candidate."
    exit 0
fi
log -w "AWG traffic probe failed with $candidate."
exit 1
