#!/bin/sh
# Build-time setup of the installed AMS for IMS.
set -eu

AMS=/usr/local/antmedia
DATA=$AMS/data

# Set key=value in a properties file, adding it if it isn't there.
set_property() {
    file=$1 key=$2 value=$3
    if grep -q "^${key}=" "$file"; then
        sed -i "s|^${key}=.*|${key}=${value}|" "$file"
    else
        printf '%s=%s\n' "$key" "$value" >>"$file"
    fi
}

# AMS keeps users (console, server.db) and streams (WebRTCAppEE, webrtcappee.db) in
# MapDB files named by db.name, relative to $AMS. Absolute names put them in one
# directory that can be a volume, so they outlive the container and image updates.
mkdir -p "$DATA"
set_property "$AMS/webapps/root/WEB-INF/red5-web.properties" db.name "$DATA/server"
set_property "$AMS/webapps/WebRTCAppEE/WEB-INF/red5-web.properties" db.name "$DATA/webrtcappee"

# What IMS needs from WebRTCAppEE, in place from the first start:
# - only streams barge-api registered are accepted
# - the REST API is reachable from barge-api, which isn't on AMS's IP allowlist
# - IP camera streams start with the server (only read when the app starts)
app=$AMS/webapps/WebRTCAppEE/WEB-INF/red5-web.properties
set_property "$app" settings.acceptOnlyStreamsInDataStore true
set_property "$app" settings.ipFilterEnabled false
set_property "$app" settings.streamFetcherAutoStart true
