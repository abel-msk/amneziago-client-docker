#!/bin/sh
set -e

ensure_rule() {
    iptables -w -C "$@" 2>/dev/null || iptables -w -A "$@"
}

case "$1" in
    INIT)
        ensure_rule INPUT -i lo -j ACCEPT
        ensure_rule OUTPUT -o lo -j ACCEPT
        ensure_rule INPUT -i eth0 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
        ensure_rule OUTPUT -o eth0 -j ACCEPT
        ensure_rule INPUT -i eth0 -m conntrack --ctstate INVALID -j DROP

        network=$(var NETWORK || :)
        if [ -n "$network" ]; then
            ensure_rule INPUT -i eth0 -p tcp -s "$network/24" -m conntrack --ctstate NEW -j ACCEPT
        fi

        iptables -w -S AWG_INPUT >/dev/null 2>&1 || iptables -w -N AWG_INPUT
        iptables -w -S AWG_OUTPUT >/dev/null 2>&1 || iptables -w -N AWG_OUTPUT
        ensure_rule INPUT -j AWG_INPUT
        ensure_rule OUTPUT -j AWG_OUTPUT
        log -i "AWG firewall chains initialized."
        ;;
    UP|DOWN)
        action=$1
        interface=$2
        [ -n "$interface" ] || exit 1

        if [ "$action" = UP ]; then
            endpoints=$(awg show "$interface" endpoints) || exit 1
        fi

        if ! {
            printf '%s\n' '*filter' '-F AWG_INPUT' '-F AWG_OUTPUT'
            if [ "$action" = UP ]; then
                printf '%s\n' \
                    '-A AWG_INPUT -i eth0 -p tcp --dport 1080 -j ACCEPT' \
                    '-A AWG_INPUT -i eth0 -p tcp --dport 8888 -j ACCEPT'
                printf -- '-A AWG_INPUT -i %s -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT\n' "$interface"
                printf -- '-A AWG_INPUT -i %s -j DROP\n' "$interface"
                printf -- '-A AWG_OUTPUT -o %s -m conntrack --ctstate NEW,ESTABLISHED -j ACCEPT\n' "$interface"

                printf '%s\n' "$endpoints" | awk '
                    $2 ~ /^[0-9.]+:[0-9]+$/ {
                        split($2, endpoint, ":")
                        printf "-A AWG_OUTPUT -p udp -d %s --dport %s -j ACCEPT\n", endpoint[1], endpoint[2]
                    }
                '
                awk '
                    $1 == "nameserver" && $2 ~ /^[0-9.]+$/ {
                        printf "-A AWG_OUTPUT -d %s -j ACCEPT\n", $2
                    }
                ' /etc/resolv.conf
            fi
            printf '%s\n' COMMIT
        } | iptables-restore -w --noflush; then
            log -e "AWG firewall update failed for $interface ($action)."
            exit 1
        fi
        log -i "AWG firewall updated for $interface ($action)."
        ;;
    *) exit 1 ;;
esac
