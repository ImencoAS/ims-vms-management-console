#!/bin/sh
# Build-time setup of the installed AMS for IMS. Works with AMS 2.7 and 3.x, Enterprise or Community.
set -eu

AMS=/usr/local/antmedia
DATA=$AMS/data
APP=WebRTCAppEE
APP_PROPERTIES=$AMS/webapps/$APP/WEB-INF/red5-web.properties

# Set key=value in a properties file, adding it if it isn't there.
set_property() {
    file=$1 key=$2 value=$3
    if grep -q "^${key}=" "$file"; then
        sed -i "s|^${key}=.*|${key}=${value}|" "$file"
    else
        printf '%s=%s\n' "$key" "$value" >>"$file"
    fi
}

# barge-api and the Imenco player use the WebRTCAppEE app, which only Enterprise ships.
if [ ! -f "$APP_PROPERTIES" ]; then
    echo "No $APP in this AMS (Community?): creating it"
    "$AMS/create_app.sh" -n "$APP" -p "$AMS"
fi

# AMS keeps users (console, server.db) and streams (webrtcappee.db) in MapDB files named
# by db.name, relative to $AMS. Absolute names put them in one directory that can be a
# volume, so they outlive the container and image updates.
mkdir -p "$DATA"
set_property "$AMS/webapps/root/WEB-INF/red5-web.properties" db.name "$DATA/server"
set_property "$APP_PROPERTIES" db.name "$DATA/webrtcappee"
# AMS 3.x ignores the console's db.name: its users are always in $AMS/server.db.
rm -f "$AMS/server.db"
ln -s "$DATA/server.db" "$AMS/server.db"

# What IMS needs from the app, in place from the first start:
# - only streams barge-api registered are accepted
# - the REST API is reachable from barge-api, which isn't on AMS's IP allowlist
# - IP camera streams start with the server (only read when the app starts)
# - cameras are pulled over TCP: over UDP a lost packet ruins a keyframe and the video can
#   stall for good while audio keeps playing
# The keys without "settings." work in 2.7 and 3.x; the stream fetcher one was renamed in 3.x.
set_property "$APP_PROPERTIES" acceptOnlyStreamsInDataStore true
set_property "$APP_PROPERTIES" ipFilterEnabled false
set_property "$APP_PROPERTIES" streamFetcherAutoStart true
set_property "$APP_PROPERTIES" startStreamFetcherAutomatically true
set_property "$APP_PROPERTIES" rtspPullTransportType tcp

# Browsers and Insight cache pages AMS sends without Cache-Control, so after an update they
# kept running the old player. Make them check play.html and the player's js/css for a new
# version every time (answered with 304 when unchanged).
WEB_XML=$AMS/webapps/$APP/WEB-INF/web.xml
if ! grep -q PlayPageExpiresFilter "$WEB_XML"; then
    sed -i 's|</web-app>|\t<filter>\n\t\t<filter-name>PlayPageExpiresFilter</filter-name>\n\t\t<filter-class>org.apache.catalina.filters.ExpiresFilter</filter-class>\n\t\t<init-param>\n\t\t\t<param-name>ExpiresDefault</param-name>\n\t\t\t<param-value>access plus 0 seconds</param-value>\n\t\t</init-param>\n\t</filter>\n\t<filter-mapping>\n\t\t<filter-name>PlayPageExpiresFilter</filter-name>\n\t\t<url-pattern>/play.html</url-pattern>\n\t\t<url-pattern>/js/*</url-pattern>\n\t\t<url-pattern>/css/*</url-pattern>\n\t</filter-mapping>\n</web-app>|' "$WEB_XML"
    grep -q PlayPageExpiresFilter "$WEB_XML"
fi
