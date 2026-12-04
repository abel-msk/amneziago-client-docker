#!/bin/sh

interface=$1
action=$2
config="/etc/amnezia/amneziawg/$interface.conf"
dns_backup="/run/awg-monitor/$interface.resolv.conf"

if [ -z "$interface" ] || [ ! -f "$config" ]; then
    exit 1
fi

case "$action" in
    UP)
        if ! /usr/bin/awg-quick up "$interface" >/dev/null 2>&1; then
            log -e "Failed to bring up $interface using awg-quick."
            exit 1
        fi
        dns=$(awk -F= '
            /^[[:space:]]*DNS[[:space:]]*=/ {
                sub(/#.*/, "", $2)
                gsub(/,/, " ", $2)
                print $2
            }
        ' "$config")
        if [ -n "$dns" ] && cp /etc/resolv.conf "$dns_backup"; then
            for server in $dns; do
                printf 'nameserver %s\n' "$server"
            done > /etc/resolv.conf
        fi
        if ! /bin/sh /app/awg/set_filter.sh UP "$interface"; then
            /bin/sh "$0" "$interface" DOWN
            exit 1
        fi
        log -i "$interface tunnel is up."
        ;;
    DOWN)
        if ip link show dev "$interface" >/dev/null 2>&1; then
            if ! /usr/bin/awg-quick down "$interface" >/dev/null 2>&1; then
                log -e "Failed to bring down $interface using awg-quick."
                exit 1
            fi
        fi
        if [ -f "$dns_backup" ]; then
            cat "$dns_backup" > /etc/resolv.conf || exit 1
            rm -f "$dns_backup" || exit 1
        fi
        /bin/sh /app/awg/set_filter.sh DOWN "$interface" || exit 1
        log -i "$interface tunnel is down."
        ;;
    *) exit 1 ;;
esac
