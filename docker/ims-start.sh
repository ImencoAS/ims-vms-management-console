#!/bin/sh
# Starts AMS. AMS_LICENSE_KEY, when set, is written to AMS's config on every start,
# so the licence follows the environment and doesn't need to be stored anywhere.
set -e

if [ -n "${AMS_LICENSE_KEY:-}" ]; then
    exec /usr/local/antmedia/start.sh -l "$AMS_LICENSE_KEY" "$@"
fi
exec /usr/local/antmedia/start.sh "$@"
