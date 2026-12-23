<!--
SPDX-License-Identifier: GPL-3.0-only
Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
-->

# Building

The full local pipeline supports Linux x86-64 and needs Bash, Git, curl, xz,
unzip, jq, system Python 3.11 or newer, Node.js 24 with npm, JDK 21, Android
SDK API 36 and a working Docker daemon. The repository downloads the pinned Flutter SDK and auxiliary
tools into ignored `.toolchain/` directories.

```sh
./localPipeline.sh
tool/build_apk.sh
```

The second command writes a release-mode APK, checksum and version into
`dist/`. It embeds the 12-character `HEAD` commit (or the value of
`--commit <sha>`) and appends `-dirty` when the checkout has uncommitted or
untracked, non-ignored changes, so the About page and the Docker image never
claim a commit that does not describe the built source. Release scripts
require a clean tree and therefore never produce a dirty identity. Without
`android/key.properties` its name includes `-debugsigned`.
That artifact can be installed directly for testing but is not a public
production release.

Run `docker build -f docker/Dockerfile -t raumfreund .` to create the nginx
download image, or `tool/docker_check.sh` to build and exercise its health
page, APK and checksum; it passes `HEAD`, marked `-dirty` on the host, as
`GIT_COMMIT`. The Docker route is the portable choice on hosts without a local
Android SDK.
