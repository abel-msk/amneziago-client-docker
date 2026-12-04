#!/bin/sh

# Keep the container alive so later health checks can retry or find new configs.
/bin/sh /app/awg/healthcheck.sh init || log -w "AWG tunnel is not ready yet."
exit 0
