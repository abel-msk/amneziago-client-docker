#!/bin/sh
log -d "Running health checks."

# if [ ! -z "$(var HEALTH_CHECK)" ] && [ "$(var HEALTH_CHECK)" == "true" ]
# then
#
# fi

#
# Find all healtcheck.sh files
#
CHECKS="$(find /app/*/ -type f -name healthcheck.sh)";

for filepath in $CHECKS ; do

    #
    # Ensure execution rights and execute file
    #
    log -v "Executing $filepath."
    chmod +x $filepath    
    $filepath

    #
    # Check outcome
    #
    if [ $? -eq 1 ]; then
        log -d "Check $filepath failed."
        exit 1;
    fi
done

exit 0;
