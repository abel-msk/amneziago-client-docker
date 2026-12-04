#!/bin/sh

if [ -z "$SOCKS_USERNAME" ] || [ -z "$SOCKS_PASSWORD" ]; then
    log -w "SOCKS proxy is disabled. Set SOCKS_USERNAME and SOCKS_PASSWORD to enable it."
    exit 0
fi

exec /usr/bin/microsocks -p 1080 -u "$SOCKS_USERNAME" -P "$SOCKS_PASSWORD"
