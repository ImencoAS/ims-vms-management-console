#!/bin/sh
# Starts AMS with this site's licence key. AMS keeps the key in conf/red5.properties, inside
# the container, so a key entered in the console was lost whenever the container was
# recreated (an update, a settings change). The key AMS starts with is:
#  1. AMS_LICENSE_KEY from the environment (ims.env, or Tedder), when it's set
#  2. otherwise the last key AMS had, saved in data/, which is a volume
# Clearing the key in the console doesn't clear the saved one; set another key instead.
set -e

AMS=/usr/local/antmedia
PROPERTIES=$AMS/conf/red5.properties
SAVED=$AMS/data/licence-key

key=${AMS_LICENSE_KEY:-}
if [ -z "$key" ] && [ -s "$SAVED" ]; then
    key=$(cat "$SAVED")
    echo "ims-start: no AMS_LICENSE_KEY, using the AMS licence key saved in $SAVED"
fi

# AMS writes a key entered in the console to red5.properties straight away; save it.
(
    umask 077
    while sleep 30; do
        current=$(sed -n 's/^server\.licence_key=//p' "$PROPERTIES" | tail -n 1)
        if [ -n "$current" ] && [ "$current" != "$(cat "$SAVED" 2>/dev/null)" ]; then
            printf '%s\n' "$current" >"$SAVED.tmp" && mv "$SAVED.tmp" "$SAVED"
            echo "ims-start: saved the AMS licence key to $SAVED"
        fi
    done
) &

if [ -n "$key" ]; then
    exec $AMS/start.sh -l "$key" "$@"
fi
exec $AMS/start.sh "$@"
