#!/bin/sh

# This script is executed before starting MPS

set -x

# Download and run shell script provided in $PRE_STARTUP_SCRIPT_URL
echo "PRE_STARTUP_SCRIPT_URL=$PRE_STARTUP_SCRIPT_URL"
if [ -n "$PRE_STARTUP_SCRIPT_URL" ]; then
  mkdir -p /tmp/prestartup
  cd /tmp/prestartup || exit 1
  if curl --fail --silent --show-error --location --retry 5 -o /tmp/prestartup/script.sh "$PRE_STARTUP_SCRIPT_URL"; then
    chmod +x /tmp/prestartup/script.sh
    /tmp/prestartup/script.sh
  else
    echo "Download of the pre-startup script failed"
  fi
else
  echo "Not downloading any pre-startup script"
fi

/update-recent-projects.sh
