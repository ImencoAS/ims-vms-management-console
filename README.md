### Prerequisites

You're going to need
* npm
* nodejs
* Angular

You can install Angular with this command:
```
npm install -g @angular/cli@10.0.5 
```

**Angular is not needed if you are only doing changes to WebRTCAppEE**
**Skip to "how to package the build files" if no changes to the root folder**
  
### Installation


1. Clone the repo. If using the CLI, make sure you have an SSH key set up(or, better yet, a private key) or simply log in with Github Desktop.
   ```sh
   git clone https://github.com/ImencoAS/ims-vms-management-console
   ```
2. Install NPM packages inside `root/`
   ```sh
   cd root && npm install
   ```

<!-- USAGE EXAMPLES -->
## Usage

You will need Node version 16 for this to work.
I recommend using [nvm](https://github.com/nvm-sh/nvm)

Then you simply can write `nvm use 16`

To run the web interface locally, use this command:

```sh
  ng serve
```

You might want to update the endpoint to a server running Ant Media Server to be able to login.
That is done in: `rest.service.ts`

```js
        }
        if (location.port == "4200")
        {
            //if it is angular development
            HTTP_SERVER_ROOT = "//" + location.hostname + ":5080/"; //CHANGE THIS TO THE IP OF THE SERVER: HTTP_SERVER_ROOT = "//" + "10.2.34.176" + ":5080/"
        }
        else if (location.protocol.startsWith("https")){
            HTTP_SERVER_ROOT = "https://" + location.hostname + ":" + location.port + "/";
        }
```



To check the console builds the way the image builds it (Docker, no Node needed):

```sh
  make console
```

### Where the console comes from

`root/` is Ant Media's own management console
([ant-media/Ant-Media-Management-Console](https://github.com/ant-media/Ant-Media-Management-Console)) at the
tag of the AMS release in `ams.env` (now `ams-v3.2.0`), with Imenco's branding on top: name and logo, dark
theme, "Recordings" for VoD, and no Logs, Support or consultancy links in the menu. Keep the branding in its
own commit and don't change console logic here, so the console always matches the REST API of the AMS
release it ships with.

When moving to another AMS release, move the console with it:

```sh
git -C ../Ant-Media-Management-Console fetch --tags
git rm -rq root && mkdir root
git -C ../Ant-Media-Management-Console archive ams-v<version> | tar -x -C root && rm -rf root/.github
git add root && git commit -m "Use Ant Media's <version> management console as the base of the IMS console"
git cherry-pick <the branding commit>   # resolve conflicts by keeping their logic and our text/images
```

## The media server image

This repo builds `imenco/antmediaserver`, the media server of IMS: Ant Media Server Enterprise with this
console and the Imenco player (`WebRTCAppEE/`) on top. It is deployed with the rest of IMS from
[ims-deploy](https://github.com/ImencoAS/ims-deploy).

Images are tagged `<AMS version>-<console version>`, e.g. `3.2.0-1.1.0`. The image holds the licensed AMS
zip and this repo is a public fork, so CI only checks that the console builds. Images are built and pushed
from a PC with `release.sh` (Git Bash on Windows):

1. Put the zip named in `ams.env` in `ams/` and `docker login` as a Docker Hub user that can push to imenco.
2. `./release.sh test` pushes `imenco/antmediaserver:<AMS version>-sha-<commit>` from what's checked out,
   to try on a test box.
3. Once it's merged, `git checkout master && git pull`, then `./release.sh 1.1.0` pushes
   `imenco/antmediaserver:3.2.0-1.1.0` and tags the commit `v1.1.0`. Put the image in ims-deploy's
   `compose.yaml` to roll it out.

`release.sh` refuses a zip that doesn't match `AMS_ZIP_SHA256`, a version that's already released, and a
Docker Hub repository that's public.

What the image does beyond stock AMS (`docker/`):

- AMS's databases (users in `server.db`, streams in `webrtcappee.db`) are in `/usr/local/antmedia/data`,
  which IMS mounts as a volume, so they survive updates.
- The licence key is applied every time AMS starts: `AMS_LICENSE_KEY` from the environment, or else the
  last key AMS had (also one entered in the console), which is saved in `data/licence-key`. Other settings
  changed in the console are reset when the container is recreated; put what IMS needs in the image.
- WebRTCAppEE accepts only streams barge-api registered, has the REST IP filter off, starts IP camera
  streams with the server and pulls cameras over TCP (over UDP a lost packet can stall the video for good). barge-api creates the admin user and puts these settings back if they're changed.
- `WebRTCAppEE/play.html` is the player Insight embeds. It runs the AMS release's own player
  (`js/embedded-player.js`) with Imenco's look (`css/imenco-player.css`: no controls, video fills the frame)
  and pauses/resumes on `postMessage({msg: "pause" | "play", streamID})`. Only override files the AMS
  release doesn't ship; copying player JavaScript from one AMS release onto another breaks playback.
  Community edition only plays HLS, so ask for `playOrder=webrtc,hls` to have it fall back. The player
  never goes back to WebRTC by itself, so while it's on HLS the tile shows "HLS" and a hidden copy of the
  page tries WebRTC every 30 s; the tile only reloads once that connects.
- `play.html` and the player's `js/` and `css/` are sent with `Cache-Control: max-age=0`, so browsers and
  Insight load the new player after an update instead of a cached old one.

### Moving to another AMS release

The AMS zip is licensed: never commit it, attach it to anything in this public repo, or push the image
anywhere public.

1. Download the release from antmedia.io. It only hands out the latest release, so keep the zip of every
   AMS version still in use somewhere private where whoever releases can get it.
2. Set `AMS_VERSION`, `AMS_ZIP` and `AMS_ZIP_SHA256` (`sha256sum <zip>`) in `ams.env`. A newer AMS may need
   a newer `AMS_INSTALLER_COMMIT` and `UBUNTU_VERSION`, and the console moves with it (see above).
3. `./release.sh test`, try it, merge, then release.

### Building locally

Put the zip from `ams.env` in `ams/`, then `make build` (any OS with Docker and make). `make run` starts it
with its data in `./.data`.

Info about CSS. CSS is handled by GULP, which you can read more about here: https://gulpjs.com/
