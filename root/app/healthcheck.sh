#!/bin/sh

for check in /app/*/healthcheck.sh; do
    [ -f "$check" ] || continue
    if ! /bin/sh "$check"; then
        printf 'Health check failed: %s\n' "$check" >&2
        exit 1
    fi
done
