# syntax=docker/dockerfile:1.29.0@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
#
# Raumfreund – reproducible Android build and APK download server.
#
# Stages:
#   toolchain  pinned JDK 21, Android SDK (cmdline-tools 24.0, platforms 35
#              and 36, build-tools 36.0.0, platform-tools 37.0.4, NDK 28.2,
#              CMake 3.22.1) and Flutter (.flutter-version)
#   build      runs the Dart quality gates (format, analyze, tests, coverage)
#              unless DART_GATES=skip, and builds the release APK via
#              tool/build_apk.sh
#   runtime    unprivileged nginx serving a download page + APK on port 8080
#
# Build:  docker build -f docker/Dockerfile -t raumfreund .
# Run:    docker run --rm -p 8080:8080 raumfreund   → http://localhost:8080
# Signing material is passed as BuildKit secret "keystore_properties" plus
# "keystore" (see "Signed build with Docker" in docs/releasing.md); without it
# the APK is debug-signed and named *-debugsigned.apk.

FROM eclipse-temurin:21-jdk-noble@sha256:94b1944cddd1829ecf6adec6f7b0dd9eb8727320d91309cf053ee9429baf5630 AS toolchain

ARG ANDROID_CMDLINE_TOOLS_BUILD=17093898
ARG ANDROID_CMDLINE_TOOLS_SHA256=c71a5ad028f8cd0ed744b0876beb0007f93d082a7ba3e215685bb2b6420da9d3
ARG ANDROID_PLATFORM_TOOLS_VERSION=37.0.4
ARG ANDROID_PLATFORM_TOOLS_SHA256=dc3b78d8707b2163a510bc6a4715315e7735df71282d5112544fceeb96ad9ec8
ENV ANDROID_HOME=/opt/android-sdk \
    ANDROID_SDK_ROOT=/opt/android-sdk \
    PUB_CACHE=/opt/pub-cache \
    FLUTTER_SUPPRESS_ANALYTICS=true \
    LANG=C.UTF-8
ENV PATH="${ANDROID_HOME}/cmdline-tools/latest/bin:${PATH}"

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils \
    && rm -rf /var/lib/apt/lists/*

RUN curl -sSfL --retry 3 --retry-all-errors -o /tmp/tools.zip \
        "https://dl.google.com/android/repository/commandlinetools-linux-${ANDROID_CMDLINE_TOOLS_BUILD}_latest.zip" \
    && echo "${ANDROID_CMDLINE_TOOLS_SHA256}  /tmp/tools.zip" | sha256sum --check \
    && mkdir -p "${ANDROID_HOME}/cmdline-tools" \
    && unzip -q /tmp/tools.zip -d "${ANDROID_HOME}/cmdline-tools" \
    && mv "${ANDROID_HOME}/cmdline-tools/cmdline-tools" "${ANDROID_HOME}/cmdline-tools/latest" \
    && rm /tmp/tools.zip \
    && yes | sdkmanager --licenses >/dev/null \
    && sdkmanager --install "platforms;android-36" "build-tools;36.0.0" \
        "ndk;28.2.13676358" >/dev/null

# The jni package (used by shared_preferences_android) builds libdartjni.so
# with CMake 3.22.1. Install it here to avoid downloading it during the build.
RUN sdkmanager --install "cmake;3.22.1" >/dev/null

# The same package compiles against Android platform 35. sdkmanager only knows
# the newest revision of a platform, so a new one stops the build here until it
# is accepted on purpose. platform-tools has no version in its package name and
# is therefore taken from its versioned archive.
RUN sdkmanager --install "platforms;android-35" >/dev/null \
    && grep -qx 'Pkg.Revision=2' "${ANDROID_HOME}/platforms/android-35/source.properties" \
    && grep -qx 'Pkg.Revision=2' "${ANDROID_HOME}/platforms/android-36/source.properties" \
    && curl -sSfL --retry 3 --retry-all-errors -o /tmp/platform-tools.zip \
        "https://dl.google.com/android/repository/platform-tools_r${ANDROID_PLATFORM_TOOLS_VERSION}-linux.zip" \
    && echo "${ANDROID_PLATFORM_TOOLS_SHA256}  /tmp/platform-tools.zip" | sha256sum --check \
    && unzip -q /tmp/platform-tools.zip -d "${ANDROID_HOME}" \
    && rm /tmp/platform-tools.zip

# Gradle must not add SDK packages in whatever version is current: a missing
# package fails the build instead.
ENV GRADLE_OPTS="-Dorg.gradle.project.android.builder.sdkDownload=false"

WORKDIR /src
COPY .flutter-version .flutter-sha256 ./
COPY tool/flutter.sh tool/flutter.sh
RUN git config --global --add safe.directory '*' \
    && tool/flutter.sh --ensure \
    && tool/flutter.sh precache --android

FROM toolchain AS build
COPY pubspec.yaml pubspec.lock ./
RUN tool/flutter.sh pub get --enforce-lockfile
COPY . .
ARG GIT_COMMIT=unknown
# Same gates as ./localPipeline.sh for the Dart side; shell and Kotlin linters
# run in the regular pipeline/CI because they need extra tools. A plain build
# runs the gates. Only two callers skip them: localPipeline.sh after they passed
# in the same run, and docker.yml, which publishes nothing before the CI run of
# the same commit has succeeded.
ARG DART_GATES=run
RUN case "${DART_GATES}" in \
    run) ./localPipeline.sh --only toolchain,deps,format,analyze,test,coverage ;; \
    skip) echo "Dart gates skipped, the caller has to run them" ;; \
    *) echo "DART_GATES must be run or skip" >&2; exit 1 ;; \
    esac
RUN --mount=type=cache,target=/root/.gradle \
    --mount=type=secret,id=keystore_properties,required=false \
    --mount=type=secret,id=keystore,required=false \
    if [ -f /run/secrets/keystore_properties ]; then \
        cp /run/secrets/keystore_properties android/key.properties \
        && cp /run/secrets/keystore android/upload-keystore.jks; \
    fi \
    && tool/build_apk.sh --commit "${GIT_COMMIT}" \
    && rm -f android/key.properties android/upload-keystore.jks \
    && docker/render_index.sh dist docker/index.html.template dist/index.html

FROM nginxinc/nginx-unprivileged:1-alpine@sha256:b5047b9b76845eac124358373c6852377c52e4b05834a47647e955dd91cb8f1e AS runtime
ARG GIT_COMMIT=unknown
LABEL org.opencontainers.image.title="Raumfreund" \
      org.opencontainers.image.description="Raumfreund Android APK download server (friendly noise traffic light)" \
      org.opencontainers.image.source="https://github.com/marcelpetrick/Raumfreund" \
      org.opencontainers.image.licenses="GPL-3.0-only" \
      org.opencontainers.image.revision="${GIT_COMMIT}"
COPY docker/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /src/dist/ /usr/share/nginx/html/
COPY LICENSE /usr/share/nginx/html/LICENSE.txt
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --retries=3 \
    CMD wget -qO- http://127.0.0.1:8080/healthz || exit 1
