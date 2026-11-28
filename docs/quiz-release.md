# Native quiz preview release — November 28, 2026

The app now answers and grades quizzes natively. This release also brings quiz
introduction, question cards, timer, fixed navigation and result breakdown closer
to the website, with both themes and large-text phone layouts.

## Deploy the backend first

Use your usual SSH connection to `root@72.60.40.150`, then run:

```bash
set -e
cd /home/qaabil.io/public_html
git pull --ff-only origin main
composer install --no-dev --optimize-autoloader --no-interaction
php artisan optimize:clear
php artisan migrate --force
php artisan quiz:preserve-history
php artisan app:optimize
```

The November 26 quiz migrations and November 27 draft migration are included.
The history command preserves currently available historical question details and
reference files; it is repeatable. Existing quiz scores are not recalculated.
Tracked website assets have been rebuilt; no server-side Node build is required.
The GitHub deployment workflow is now manual and targets the Qaabil directory;
pushing does not automatically deploy to the previous demo site. Its SSH secrets
must be configured for this server before using the optional manual workflow.

## Android preview

Verified artifact: `build/qaabil-preview/Qaabil-Android-Preview-2026-11-28.apk`.
API: `https://qaabil.io/api/v1`. Version: `1.0.0`, Android version code `20261128`.
Includes ARMv7, ARM64 and x86-64 and uses the existing preview signing identity.
The APK is a client review preview, not a store submission build.

Install after the backend deployment. Check sign-in, a course quiz, a timed
question, submission/result review, PDF download and both themes. Local demo
quizzes are database fixtures and are not copied to production by a Git push.

The development APK in Waydroid uses the local DDEV backend separately from this
production-URL preview. Never distribute an integration-test APK compiled with
credential defines.


The preview is 55.1 MiB. Signature verification passed and the signing certificate
matches the November 18 APK. All three app binaries were checked for the
production API URL and absence of local demo credentials. SHA-256:
`8a606c308567ea9f59e58200589a56b3ff393211590e263ff5f267751d37b2bf`.
The matching `.apk.sha256` file is next to the preview.

Build Flutter tests and APKs sequentially: parallel test/build commands can
rewrite generated Android plugin registration and break release compilation.


Checks: 67 Flutter tests, 37 backend tests (539 assertions), clean Flutter
analysis, and brand-font phone/tablet render review. Latest Waydroid installation
check was interrupted because Waydroid stopped; a normal local build is available
at `build/qaabil-preview/Qaabil-Development-Local.apk` for when it is reopened.
This local APK is separate from the signed production-URL APK for Zain.
