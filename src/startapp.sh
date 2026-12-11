#!/bin/sh

# This script is executed by the container to start the GUI application.

set -x

export HOME=/config/home

mkdir -p /tmp/startup
(
  cd /tmp/startup || exit 1
  /pre-startup.sh
)

exec /mps/bin/mps.sh
