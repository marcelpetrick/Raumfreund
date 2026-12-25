<!--
SPDX-License-Identifier: GPL-3.0-only
Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
-->

# Releasing

Raumfreund has two deliberately separate release types: production releases
for stores or long-lived distribution, and debug releases for immediate device
testing.

## Production release

1. Start from a clean, reviewed `main` commit and run `./localPipeline.sh`.
2. Bump with `tool/bump_version.sh`, update the changelog and rerun the gate.
   Production releases use plain `X.Y.Z` versions and `vX.Y.Z` tags.
   Prerelease versions and tags such as `X.Y.Z-rc.1` are rejected for now:
   `tool/bump_version.sh` reads and writes only `X.Y.Z+N` (and stops on
   anything else), so builds would get no version, and the README download
   link follows `/releases/latest`. `tool/check_release_version.sh` and
   `tool/publish_release.sh` share this policy (`tool/lib/release_tag.sh`).
3. Commit and push the versioned change on `main`; verify CI on that exact
   commit. Create and push the matching signed tag `vX.Y.Z` on that commit.
4. The Release workflow checks tag/version/changelog consistency, reruns the
   gate, materializes signing data, builds APK/AAB, checks the signing
   certificate, writes the validated [SBOMs](#software-bill-of-materials)
   and checksums, attests artifacts and publishes through the `release`
   environment.

Required GitHub secrets are `ANDROID_KEYSTORE_BASE64`,
`ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`.
The keystore and `android/key.properties` are ignored and removed after the
build. Missing secrets deliberately fail the workflow. Never upload a
debug-signed artifact as a production release.

**Release blocker:** `config/upload-certificate.sha256` does not exist yet,
because the upload key does not exist. It pins the certificate that may sign
production builds. `tool/write_signing_config.sh` refuses a keystore with
another certificate, which covers APK and AAB, and
`tool/verify_upload_signature.sh` checks the finished APK before anything is
attested. Without the file, or with a placeholder in it, both stop the release.

### Creating the upload key (owner, once)

The production release is blocked until the owner has created the key and
stored it as `release` environment secrets. With Google Play App Signing
this key is the *upload* key: Google signs what users install, and a lost
upload key can be reset through the Play Console. Without Play it is the
only signing key: losing it means no update can ever be installed over the
released app again.

1. Create the keystore outside the repository with the pinned JDK 21
   (`keytool` prompts for both passwords; use a password manager):

   ```sh
   keytool -genkeypair -v -storetype PKCS12 \
     -keystore ~/raumfreund-upload.jks -alias upload \
     -keyalg RSA -keysize 4096 -validity 10000 \
     -dname "CN=Marcel Petrick, O=Raumfreund, C=DE"
   ```

   Google Play requires a key valid until at least 2033-10-22; 10000 days
   cover that.
2. Back up the `.jks` file and both passwords in two separate safe places
   (e.g. the password manager and an offline medium). Never commit them;
   `*.jks` and `android/key.properties` are ignored.
3. Store the secrets in the `release` environment, so that only `v*` tags
   can use them:

   ```sh
   base64 -w0 ~/raumfreund-upload.jks |
     gh secret set ANDROID_KEYSTORE_BASE64 --env release
   gh secret set ANDROID_KEYSTORE_PASSWORD --env release
   gh secret set ANDROID_KEY_ALIAS --env release --body upload
   gh secret set ANDROID_KEY_PASSWORD --env release
   gh secret list --env release
   ```

   For a PKCS12 keystore both passwords are the same.
4. Pin the certificate's public SHA-256 fingerprint in the repository and
   commit the file. The Play Console shows the same value:

   ```sh
   {
     echo '# SPDX-License-Identifier: GPL-3.0-only'
     echo '# Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>'
     echo '# Public SHA-256 fingerprint of the upload certificate, see docs/releasing.md'
     keytool -list -v -keystore ~/raumfreund-upload.jks -alias upload |
       sed -n 's/^[[:space:]]*SHA256: *//p'
   } >config/upload-certificate.sha256
   ```

   Change it only for a deliberate key change, such as an upload key reset in
   the Play Console.

Repository settings (set 2026-10-08): `main` rejects force-pushes and
deletion and requires a linear history, also for administrators; pull
requests are not required because work happens directly on `main`. The
`release` environment accepts deployments only from `v*` tags, so the signing
secrets, once stored there, are available to tagged releases only.

Every production release contains the license inventory
[`docs/third-party-licenses.md`](third-party-licenses.md) as
`THIRD_PARTY_LICENSES.md`; refresh it when dependencies change.

### Signed build with Docker

The image build signs the APK when it gets two BuildKit secrets. The secret
`keystore_properties` is a file with these four properties, kept outside the
repository:

```properties
storeFile=upload-keystore.jks
storePassword=<keystore password>
keyAlias=upload
keyPassword=<key password>
```

`storeFile` must be exactly `upload-keystore.jks`: the build copies the secret
`keystore` to `android/upload-keystore.jks`, and Gradle looks for the file below
`android/`. In a properties file a backslash in a password is written as `\\`.

```sh
docker build -f docker/Dockerfile -t raumfreund \
  --no-cache-filter build \
  --secret id=keystore_properties,src="$HOME/raumfreund-key.properties" \
  --secret id=keystore,src="$HOME/raumfreund-upload.jks" .
```

`--no-cache-filter build` is needed because BuildKit does not notice changed
secrets: it would reuse the layer of an earlier unsigned build. Both files are
deleted in the same build step and are not part of the image. The APK is then
named `raumfreund-X.Y.Z.apk`; a name with `-debugsigned` means the secrets were
not used. This route does not compare the certificate with the pin; publish
production builds only through the Release workflow.

## Software bill of materials

Every production and debug release contains `raumfreund-X.Y.Z.spdx.json`, an
SPDX 2.3 document, and `raumfreund-X.Y.Z.cdx.json`, a CycloneDX 1.6 document
with the same content. Both list what the app ships: the app, the Dart runtime
packages, Flutter framework, engine and Dart runtime, the Android libraries,
and the bundled font, shaders and alarm sound, each with version (or
checksum) and licence. They name the published APK (and AAB) with SHA-1 and
SHA-256. Build tools and test packages are not in them.

`tool/build_sbom.sh` is the only source. It takes versions from the build and
licences from [`third-party-licenses.md`](third-party-licenses.md), fails when
the two differ, a licence is missing or the app bundles an unknown asset, font
or sound, and validates the results with the official SPDX validator
(`spdx-tools`) and the strict validator of the official CycloneDX library
(`cyclonedx-python-lib`). Either both files are written or neither. The pipeline
step `sbom` does the same for every commit (`reports/sbom/`, CI artifact
`raumfreund-sbom`). To check downloaded files yourself:

```sh
.toolchain/venv/bin/python -m spdx_tools.spdx.clitools.pyspdxtools \
  --infile raumfreund-X.Y.Z.spdx.json
.toolchain/venv/bin/python -I tool/license_inventory/validate_cyclonedx.py \
  raumfreund-X.Y.Z.cdx.json
```

No output and exit code 0 mean valid. The same commit and artifacts give the
same bytes. The licences of the Android libraries are the documented ones, not
re-read from their POM files (see the open points of the inventory).

In the CycloneDX file the `bom-ref` of an element is its SPDX identifier. The
SPDX relationships appear as follows; the generator fails on any other one and
checks that every `bom-ref` is unique and every reference exists.

| SPDX | CycloneDX |
| --- | --- |
| `DESCRIBES` | the app is `metadata.component`; APK and AAB are `file` components |
| `DEPENDS_ON` | `dependencies` |
| `CONTAINS` | property `raumfreund:sbom:contained-in` of the contained component: the `bom-ref` of its container (for example the engine for the Dart runtime, the app for the alarm sound) |
| `GENERATED_FROM` | `pedigree.ancestors` (the recordings of the alarm sound, the app of an APK) |

All components are at the top level, because scanners such as Trivy drop nested
ones. A `dependencies` entry exists only where the dependencies are known (the
app, the Flutter framework and the Dart packages); an empty list means none, a
missing entry means unknown, as for the Android libraries. Maven components
have `group` and `name`. The two sound recordings do not ship, so they appear
only as ancestors of the alarm sound. The app as ancestor of an APK is a copy
without `bom-ref`; its property `raumfreund:sbom:ref` names the original. The
metadata property `raumfreund:sbom:commit` is the full commit, with `-dirty`
for a build of a modified checkout.
The explanation of a `LicenseRef-` licence is a property of the component that
uses it, because a licence expression cannot carry a text.

## Debug APK release

A debug release follows the AndroidCatEars precedent and needs no production
keystore. It is an installable APK for sideloading and testing, not a Play Store
artifact. One command does the whole flow:

```sh
tool/release_debug.sh --dry-run   # checks, build, verification, prints the notes
tool/release_debug.sh             # same, then tags debug-vX.Y.Z-buildN and publishes
```

1. Start from a `main` commit for which `./localPipeline.sh` passed, bumped
   with `tool/bump_version.sh`, committed and pushed.
2. The script refuses to continue unless it is on `main`, the tree is clean,
   `HEAD` equals `origin/main`, `gh` is authenticated, `origin` is a GitHub
   repository, the tag `debug-vX.Y.Z-buildN` exists neither locally nor on
   `origin` (an unreachable `origin` also stops it),
   `android/key.properties` is absent (that would be a production-signed
   build), `config/debug-release-certificate.sha256` holds one SHA-256
   fingerprint and both SBOM validators are installed. A git query that fails
   (status, fetch, `HEAD`, `origin/main`, local or remote tag) stops it instead
   of counting as clean, equal or absent. It then collects the `CHANGELOG.md`
   entries since the previous debug release and stops if the current version
   has none, all before anything is built, tagged or pushed.
3. It builds with `tool/build_apk.sh --commit <12-char sha>`, then verifies
   `SHA256SUMS`, the package name, `versionName`/`versionCode` against
   `pubspec.yaml`, the absence of `android.permission.INTERNET` (`aapt2`), the
   `CN=Android Debug` signature and that the APK has exactly one signer whose
   certificate SHA-256 equals the pinned fingerprint (`apksigner`). The tools
   come from `$ANDROID_HOME`, `$ANDROID_SDK_ROOT` or
   `~/Android/Sdk/build-tools/36.0.0`. Then it writes and validates the
   [SBOMs](#software-bill-of-materials) of this APK and adds them to
   `SHA256SUMS`; without valid SBOMs nothing is tagged.
4. It renders release notes (debug warning, installation, commit, version,
   API levels, certificate and APK SHA-256, permissions, the collected
   `CHANGELOG.md` entries), creates and pushes the annotated tag and runs
   `gh release create --latest` with the APK, `SHA256SUMS`, `VERSION` and the
   two SBOMs.
   Every `gh` call names `origin`'s repository with `--repo`, so the script
   may be started from any directory. The release is not a prerelease
   because the README download badge follows `/releases/latest`.

### Failed publication

The script inspects `origin` before it deletes anything and names the state
it leaves behind:

- **Tag push failed.** If `origin` does not have the tag, the local tag is
  deleted and nothing was published; simply retry. If `origin` has the same
  tag (the push succeeded despite the error), publication continues. If
  `origin` cannot be queried or has a different tag, everything is kept and
  the message lists the commands to check and clean up by hand.
- **`gh release create` failed.** The release may still exist as a draft or
  behind a lost response. Only when a successful `gh release list` (drafts
  included) shows no release for the tag are the remote and local tags
  deleted, each deletion checked. If a release uses the tag, or the listing
  fails, both tags are kept: inspect it with
  `gh release view <tag> --repo marcelpetrick/Raumfreund` and publish or
  delete it by hand before removing the tag.

### Why debug releases are built locally

Android only installs an update over an existing app when the signing
certificate matches. GitHub runners generate a fresh debug keystore for every
run, so a CI-built debug APK could never update an earlier one. Debug releases
are therefore signed with this machine's `~/.android/debug.keystore`
(certificate SHA-256 `C5:55:29:41:…:4F:49`); the digest is printed in every
release's notes. `config/debug-release-certificate.sha256` must hold its full
public fingerprint, taken from a downloaded published release with
`apksigner verify --print-certs`; without a valid value the script stops
before building, and an APK with any other signer is refused before anything
is tagged. Change the pin only for a
deliberate key change, which forces testers to uninstall once. **Risk:** if
that keystore is lost, testers must uninstall
Raumfreund once before they can install a new debug release. Back it up like a
key, but never commit it.

The tag must not match the production `v*` trigger. The title, artifact name and
notes must say **debug**; the release must not be presented as Google Play or
production signed. It may be the latest GitHub release so the README download
link remains useful. No Android signing secrets are required for this path.

Rollback means marking the affected release as a prerelease, documenting the
problem, fixing forward with a new version/build number and publishing a new
tag. Published Android version codes are never reused.
