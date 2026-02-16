#!/bin/sh

INT_NAME=$(var INT_NAME)
REMOTE_IP=$(var REMOTE_IP)
REMOTE_PORT=$(var REMOTE_PORT)
NETWORK=$(var NETWORK) 

if [ ! -z "$INT_NAME" ]; then
    if [ $1 == "UP" ]; then
        iptables -A INPUT -i lo -j ACCEPT
        iptables -A OUTPUT -o lo -j ACCEPT

        iptables -D INPUT -i eth0 -j ACCEPT
        iptables -I INPUT -i eth0 -m conntrack --ctstate RELATED,ESTABLISHED  -j ACCEPT
        iptables -A OUTPUT -o eth0 -j ACCEPT

        iptables -A INPUT -i eth0 -m conntrack --ctstate INVALID -j DROP
        iptables -P OUTPUT DROP

        iptables -A INPUT -i eth0 -p tcp --dport 8888 -j ACCEPT
        iptables -A INPUT -i eth0 -p tcp -s "${NETWORK}/24" -m conntrack --ctstate NEW,RELATED,ESTABLISHED -j ACCEPT
        
        iptables -A INPUT -p tcp -s "${REMOTE_IP}/32" -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
        iptables -A OUTPUT -p tcp -d "${REMOTE_IP}/32" --dport  "${REMOTE_PORT}" -j ACCEPT
        
        iptables -I INPUT -i "$INT_NAME" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT       
        iptables -I OUTPUT -o "$INT_NAME"  -m conntrack --ctstate NEW,ESTABLISHED -j ACCEPT

        NS=$(cat /etc/resolv.conf | grep "nameserver" | sed 's/nameserver \(.*\)/\1/g')
        for s in $NS
        do
            iptables -A OUTPUT -d $s -j ACCEPT
        done
    else 
        iptables -D INPUT -i eth0 -m conntrack --ctstate RELATED,ESTABLISHED  -j ACCEPT
        iptables -I INPUT -i eth0 -j ACCEPT

        iptables -D OUTPUT -p tcp -d "${REMOTE_IP}/32" --dport  "${REMOTE_PORT}" -j ACCEPT
        iptables -D INPUT -p tcp -s "${REMOTE_IP}/32" -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT

        iptables -D INPUT -i "$INT_NAME" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEP        
        iptables -D OUTPUT -o "$INT_NAME"  -m conntrack --ctstate NEW,ESTABLISHED -j ACCEPT
    fi
 fi
