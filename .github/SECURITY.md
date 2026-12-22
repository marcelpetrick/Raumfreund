<!--
SPDX-License-Identifier: GPL-3.0-only
Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
-->

# Security policy

## Supported versions

Only the [latest release](https://github.com/marcelpetrick/Raumfreund/releases/latest)
is supported. Fixes appear in a new release; older ones are not patched. Please
check that the problem still exists there before you report it.

## Reporting a vulnerability

Please do **not** open a public issue, discussion or pull request for a
vulnerability. Report it privately to the maintainer, Marcel Petrick:

1. Preferred: GitHub's private form,
   [Report a vulnerability](https://github.com/marcelpetrick/Raumfreund/security/advisories/new).
   Only you and the maintainer can read the report.
2. Without a GitHub account: email <mail@marcelpetrick.it> with "Raumfreund
   security" in the subject.

German and English are both fine. Helpful details are:

- the app version and build number (shown on the About page), the Android
  version and the device;
- what an attacker could achieve, and what they need for it;
- the steps to reproduce it, ideally with a minimal example;
- a suggested fix, if you have one.

Do not include captured audio, keystores, signing passwords or other people's
personal data.

## What happens next

One person maintains Raumfreund in their spare time, so there are no guaranteed
response times and there is no bug bounty. The maintainer confirms the report,
assesses it, keeps you informed and prepares a fix privately. Please keep the
details confidential until a fixed release is available; the publication is
agreed with you. You are credited in the advisory if you wish.

## Scope

These reports have priority:

- microphone use without the user's knowledge, or outside a measurement;
- audio or personal data that is stored or leaves the device;
- mistakes in permission handling, or an Internet permission in a release;
- release signing, and the integrity of the published APKs and Docker images;
- vulnerable dependencies that affect the app, its build or its workflows.

Out of scope are attacks that need a rooted or already compromised device, and
vulnerabilities in Android, Flutter or GitHub themselves; please report those to
their projects. The debug certificate of the published test builds is
intentional and described in [releasing.md](../docs/releasing.md).

Ordinary defects without a security impact belong in the
[public issues](https://github.com/marcelpetrick/Raumfreund/issues). How the app
handles data is described in [privacy.md](../docs/privacy.md).
