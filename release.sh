#!/usr/bin/env bash
# Builds the IMS media server image on this machine and pushes it to Docker Hub. The AMS zip is licensed
# and this repo is public, so the image can't be built by CI.
#
#   ./release.sh 1.1.0   master -> imenco/antmediaserver:<AMS version>-1.1.0, then tags the commit v1.1.0
#   ./release.sh test    what's checked out -> imenco/antmediaserver:<AMS version>-sha-<commit>, for a test box
#
# Needs Docker (Git Bash on Windows), `docker login` as a Docker Hub user that can push to imenco, and the
# zip named in ams.env in ams/.
set -euo pipefail
cd "$(dirname "$0")"

IMAGE=imenco/antmediaserver
die() { echo "release.sh: $*" >&2; exit 1; }

set -a
. ./ams.env
set +a

case "${1:-}" in
  test)
    tag="$AMS_VERSION-sha-$(git rev-parse --short=8 HEAD)"
    [ -z "$(git status --porcelain)" ] || tag="$tag-dirty"
    ;;
  [0-9]*.[0-9]*.[0-9]*)
    version=$1
    tag="$AMS_VERSION-$version"
    [ -z "$(git status --porcelain)" ] || die "commit or stash your changes first"
    git fetch -q origin master
    [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/master)" ] ||
      die "releases are built from master as it is on GitHub: git checkout master && git pull"
    if git rev-parse -q --verify "refs/tags/v$version" >/dev/null ||
       [ -n "$(git ls-remote --tags origin "refs/tags/v$version")" ]; then
      die "v$version is already released; pick the next version"
    fi
    ;;
  *)
    sed -n '5,6p' "$0" >&2
    exit 1
    ;;
esac

zip="ams/$AMS_ZIP"
[ -f "$zip" ] || die "$zip is missing; get it from wherever Imenco keeps the AMS zips"
actual=$(sha256sum "$zip" | cut -d' ' -f1)
[ "$actual" = "$AMS_ZIP_SHA256" ] || die "$zip has sha256 $actual, but ams.env expects $AMS_ZIP_SHA256"

# Anyone could pull AMS from a public repository
status=$(curl -s -o /dev/null -w '%{http_code}' "https://hub.docker.com/v2/repositories/$IMAGE/")
[ "$status" != 200 ] || die "$IMAGE is public on Docker Hub; make it private before pushing AMS to it"

echo "Building $IMAGE:$tag"
docker buildx build --platform linux/amd64 --load -t "$IMAGE:$tag" \
  --build-arg AMS_ZIP="$AMS_ZIP" \
  --build-arg AMS_INSTALLER_COMMIT="$AMS_INSTALLER_COMMIT" \
  --build-arg UBUNTU_VERSION="$UBUNTU_VERSION" \
  .

docker push "$IMAGE:$tag" || die "push failed; run docker login with a user that can push to imenco"

if [ -n "${version:-}" ]; then
  git tag -a "v$version" -m "$IMAGE:$tag"
  git push -q origin "v$version"
  echo "Released $IMAGE:$tag and tagged v$version. Put the image in ims-deploy's compose.yaml to roll it out."
else
  echo "Pushed $IMAGE:$tag"
fi
