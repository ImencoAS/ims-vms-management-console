# syntax=docker/dockerfile:1

# The IMS media server: Ant Media Server with Imenco's management console and player on
# top. `make build` builds it, with the build args from ams.env and the zip it names in ams/.

ARG UBUNTU_VERSION

# --- Management console (Angular 10, which needs Node 16) -------------------------
FROM node:16-bullseye AS console
WORKDIR /src
COPY root/package.json root/package-lock.json root/patch.js ./
RUN npm ci
COPY root/ ./
RUN npx ng build --prod --output-path /out/root

# --- Ant Media Server ---------------------------------------------------------------
FROM ubuntu:${UBUNTU_VERSION}

ARG AMS_ZIP
ARG AMS_INSTALLER_COMMIT
ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates rsync curl wget iproute2 cron logrotate busybox

COPY ams/${AMS_ZIP} /tmp/ams/
RUN test -n "${AMS_ZIP}" -a -n "${AMS_INSTALLER_COMMIT}" \
 && cd /tmp/ams \
 && curl -fsSL -o install_ant-media-server.sh "https://raw.githubusercontent.com/ant-media/Scripts/${AMS_INSTALLER_COMMIT}/install_ant-media-server.sh" \
 && bash install_ant-media-server.sh -i "${AMS_ZIP}" -s false \
 && rm -rf /tmp/ams /var/lib/apt/lists/*

# The WebRTCAppEE app, databases in /usr/local/antmedia/data and IMS's app settings; see the script
COPY --chmod=755 docker/configure-ams.sh docker/ims-start.sh /usr/local/bin/
RUN configure-ams.sh

# Imenco's console, and Imenco's player page on top of the AMS release's own player
COPY --from=console /out/root/ /usr/local/antmedia/webapps/root/
COPY WebRTCAppEE/ /usr/local/antmedia/webapps/WebRTCAppEE/
RUN test -f /usr/local/antmedia/webapps/WebRTCAppEE/js/embedded-player.js \
 || { echo "This AMS release has no js/embedded-player.js, which WebRTCAppEE/play.html runs on" >&2; exit 1; }

EXPOSE 5080 5443

HEALTHCHECK --interval=30s --timeout=10s --start-period=120s --start-interval=5s --retries=3 \
    CMD curl -fsS -o /dev/null http://localhost:5080/rest/v2/liveness || exit 1

ENTRYPOINT ["/usr/local/bin/ims-start.sh"]
