#!/bin/sh

REMOTE_IP=""
LOG="/tmp/$$.ex.log"
CONF_PATH="/etc/amnezia/amneziawg"
USE_FW="yes"
REMOTE_PORT=""
REMOTE_IP=""

chmod +x /app/awg/set_filter.sh

function get_remote_ip {
    local fn=$1
    local remote=$(grep Endpoint $fn | sed -e  's/.*= \([0-9\.]*\):.*/\1/g')
    log -i  "Get remote IP: $remote"
    REMOTE_PORT=$(grep Endpoint /config/awg0.conf  | sed -e  's/.*= [0-9\.]*:\([0-9]*\)/\1/g')
    REMOTE_IP=$(grep Endpoint $fn | sed -e  's/.*= \([0-9\.]*\):.*/\1/g')
    var REMOTE_PORT "$REMOTE_PORT"
    var REMOTE_IP "$REMOTE_IP" 
    echo $remote
}

function add_route  {
    local ip_addr=$1
    local def_gw=$(ip route | awk '/default/ { print $3 }')
    route add -host $ip_addr gw $def_gw 2>/dev/null
    log -i "Adding route for tunnel remote endpoint $ip_addr through $def_gw";
}

function set_dns {
    echo "" > /etc/resolv.conf
    for  server in $@; do
        echo "nameserver $server" >> /etc/resolv.conf
    done
}

##
##  Run
##

INT_CONF=$(find /config -name "awg[0-9].conf")
if [ ! -z "$INT_CONF" ]; then
    for file in $INT_CONF; do
        INT_NAME=$(echo $file | sed 's/.*awg\([0-9]*\)\..*/awg\1/g')
        var INT_NAME "$INT_NAME"
        int_conf_file="$CONF_PATH/$INT_NAME.conf"
        mkdir -p $CONF_PATH
        cp $file  "$int_conf_file"
        chmod 600 "$int_conf_file"
        REMOTE_IP=$(get_remote_ip "$int_conf_file")
        DNS=$(grep DNS "$int_conf_file" | sed 's/DNS = \(.*\)/\1/g' | sed 's/,/ /g')

        /usr/bin/awg-quick up  "$INT_NAME" > $LOG 2>&1
        if [ $? -eq 0 ]
        then
            add_route $REMOTE_IP
            set_dns $DNS
            log -i "$INT_NAME tun interface UP"
            /app/awg/set_filter.sh "UP"
        else 
            log -e "$INT_NAME Startup error:" $(cat $LOG)
        fi
    done 
fi


