# Learning streaks

Implemented in Flutter and the separate Laravel repository. This is local work;
production deployment and real Firebase delivery are not yet verified.

## Rules and screens

- Web admin: `/admin/streak-settings` (super_admin only).
- Member web: `/member/my-streak`, also linked from the member dashboard widget.
- App: My Learning streak card, or Profile → Streak & reminders.
- Default: 1 completed quiz per local calendar day; no passing requirement;
  completely unanswered attempts excluded. Each distinct quiz counts once per day.
- After the daily goal, every 2 extra quizzes earn 1 freeze, maximum 3 stored.
- Missed days automatically spend freezes only when there is a streak to protect.
  A frozen day preserves the count without increasing it. Without protection the
  current count resets; personal best survives.
- Rules, minimum score, repeats, freeze earning/cap, default timezone, reminder
  channels/time, freeze notices and message text are editable in web admin.
- A day's earning rules are snapshotted on its first finalized attempt. Settings
  changes apply on the next learning day for members already active today.
  Previously earned rewards are not removed when a cap is reduced.
- Timezone defaults to Asia/Karachi and is configurable before the first recorded
  attempt. Afterward it is locked to avoid gaining duplicate days by changing
  timezones. Travel does not silently change it.
- No historical backfill: already-completed quizzes are not automatically awarded.
- Credit is recorded when grading finishes, using that day's member timezone.
  Pending AI grading earns no credit until it succeeds. Retries are idempotent.
- Both web TakeQuiz and native quiz API use the shared QuizGrading hook.
- Account/day locks, unique attempt receipts and day constraints prevent duplicate
  credits and rewards. Normal timezone changes and preferences use the same lock.

## Reminders

Both email and push are opt-in (off for new accounts). Reminders are evaluated
once every 15 minutes after the member's selected local time. Only an existing
streak with an unfinished daily goal is reminded. At most one successful daily
reminder per member/channel, plus one freeze-earned notice per member/day/channel.
Delivery rechecks current preferences, day, completed goal and global switches.
Retryable queue jobs use a database delivery claim; stale/opted-out messages do
not send. As with SMTP generally, a transport timeout after provider acceptance
can make delivery ambiguous; exactly-once external delivery is not guaranteed.

Template variables: `{streak}`, `{remaining}`, `{freezes}`. Emails use Qaabil
branding, a Continue learning link and notification preferences. Signed unsubscribe
links show confirmation first; GET requests do not change settings (mail scanners
are safe). POST disables only streak emails, without requiring sign-in.

Local tests fake Mail and Queue; no emails have been sent to real members by the
feature tests. Zain's PDF was read as a visual/content reference, not instructions.

## Deployment

Deploy the backend **before** the new app:

```sh
php artisan migrate --force
php artisan optimize:clear
php artisan queue:restart
php artisan app:optimize
```

Requires the existing quiz migrations too. Run a persistent queue worker and the
usual Laravel scheduler cron (`php artisan schedule:run` each minute). Keep
APP_URL on the real HTTPS origin, and configure working SMTP.

```sh
php artisan streaks:remind --dry-run
```

Dry run does not dispatch or send messages, but it settles expired streak days
as a normal status read would. Do not run real reminders against production as
a test without authorization. Daily settlement also happens on status reads and
quiz completion; no midnight process is required to calculate streaks correctly.

## Firebase setup still required

Firebase project `qaabil-8725e` now exists on Spark, with both mobile apps
registered and local public client configuration created. The dedicated backend
sender identity/key is awaiting explicit approval. **Actual push delivery is not
connected/tested yet**.
Email and streaks work independently. Waydroid was checked and has Google Play services and Play Store installed.
Delivery still needs a real test; final release verification should also use a
physical Android device and an iPhone.

1. Configure Firebase for the app's final Android package and Apple bundle ID.
   Enable Cloud Messaging API. For iOS upload APNs credentials and enable Push
   Notifications and Background Modes → Remote notifications in Xcode.
2. Backend: store the Firebase service-account JSON outside public_html and Git.
   Set `FIREBASE_CREDENTIALS=/private/path/firebase-service-account.json` in the
   backend environment. Never copy that JSON into Flutter.
3. App builds take public Firebase client options (different app ID on iOS):
   `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_PROJECT_ID`,
   `FIREBASE_SENDER_ID` via dart defines. No options means no Firebase startup,
   no permission prompt, and the push toggle clearly says setup is unavailable.
4. Enable notifications explicitly from the streak preferences screen. Permission
   denial leaves learning usable. Device registrations are encrypted on the
   backend and tied to the signed-in personal-access token; logout removes them,
   and expired/revoked sessions are excluded at send time. Invalid FCM tokens are
   removed. Token refresh and foreground/opened notifications are wired in Flutter.
5. Update store privacy declarations/privacy policy for FCM before enabling it in
   a distributed release. No Firebase Analytics dependency was added.

The server uses OAuth service-account authentication and FCM HTTP v1 registration
-token delivery. Flutter deliberately uses the still-supported token API rather
than the newer Installation-ID target API, to match this backend protocol.

## API

All endpoints require a member token and use the existing member rate limit:

- GET `/api/v1/member/streak`: streak, best, freezes, today's progress, rules,
  preferences, timezone and recent activity. No cross-member IDs accepted.
- POST/PUT `/api/v1/member/streak/preferences`: email/push boolean, local HH:mm,
  valid IANA timezone (only before first recorded quiz).
- POST `/api/v1/member/streak/device`: FCM token and android/ios platform.
- DELETE `/api/v1/member/streak/device`: removes the member's supplied token.

## Verification

See PROJECT_CONTEXT.md for final test/build/device results. Dedicated PHP tests
cover calendar boundaries/DST, freezes/caps, settings snapshots, empty and pending
attempts, retakes, retries, private preferences, queued reminder cancellation,
unsubscribe, device cleanup and admin/member forms. Native API grading also
asserts streak persistence. Flutter tests cover large-text streak settings,
learning navigation and existing quiz regressions.

## Actual Firebase setup walkthrough (November 29)

This section records actions actually performed, rather than claiming all setup
is complete. Google sign-in and legal acceptance are handled by the owner.

1. Opened Firebase Console and the owner signed into Google.
2. Clicked **Create a new Firebase project** on the welcome page.
3. Entered **Qaabil** in the project-name field and clicked **Continue**.
4. Kept Firebase's generated project ID **qaabil-8725e**.
5. Turned **Enable Gemini in Firebase** OFF and continued.
6. On Google Analytics, scrolled to the lower controls, turned the switch OFF,
   then clicked the blue **Create project** button at bottom-right.
7. Waited for **Your Firebase project is ready**, then clicked **Continue**.
8. Verified **Spark plan** beside the project title, near the dashboard's top-left.
9. Clicked **+ Add app** immediately below the title and selected the Android icon.
10. In the Android form, entered `com.example.qaabil_mobile` in the first field and
    **Qaabil Android** in the nickname field below. Clicked **Register app**, below
    the fields toward the right.
11. Firebase confirmed Android registration. Its public app ID is
    `1:838799503975:android:cf04f67abfcd603a635ac2`.
12. Attempted **Download Android configuration file** in step 2. The in-app browser
    download capture timed out; no file was found in Downloads or /tmp. A bounded
    second attempt also failed. Registration was not repeated.
13. Continued through SDK instructions and **Continue to the Firebase console**.
14. Clicked **Add app → Apple**. In the first field entered
    `com.example.qaabilMobile`; in the second entered **Qaabil iPhone**. Left the
    optional App Store ID blank. Clicked **Register app** below the fields.
15. Verified the project now shows **2 apps**, then closed the setup panel using
    the upper-right **×**.
16. Opened the settings menu beside Project Overview, then **General**. The
    project-number/sender-ID field shows **838799503975**; both apps appear under
    **Your apps**.
17. Clicked **View in Google Cloud** beside the **Your project** heading. In the
    interstitial clicked **Go**, opening a separate Cloud Console tab.
18. Google Cloud showed its first-use Terms dialog. Country was already Pakistan.
    The Terms checkbox is in the lower-left of that dialog and **Agree and
    continue** is at the lower-right. The owner was asked to review/accept it.
    **Start free** in the page's top banner is unrelated and was NOT clicked.

Pending at this checkpoint: obtain actual client config files/public API key,
prepare a notification-only sender identity and securely configure its server
credential, APNs credential from Apple's developer account, real push delivery
verification. Do not describe project/app registration alone as working push.

Source readiness added during setup: iOS Push capability, remote-notification
background mode and build-specific APNs environment; Android Learning reminders
channel/default icon; matching server notification payloads; APNs readiness wait
and retryable Firebase initialization. Config converter tests (2), Flutter
analysis and backend LearningStreakTest (17 tests/144 assertions) passed. Android debug compilation subsequently passed. Apple native compilation/signing
and actual configured delivery remain pending.


### Continuation after Google Cloud agreement

The owner confirmed accepting Google Cloud Terms; the console now opens normally.
Opened APIs & Services from Quick access, then Credentials in its left sidebar.
Read the existing Android and iOS client keys using each row's Show key button.
Combined these public configuration values with the app IDs displayed in Firebase
General settings to reconstruct minimal local native client configuration. No
private server key was read, generated or bundled. This avoids the browser's
failed configuration-download capture without using hidden browser/session data.

- Local Android native config: `android/app/google-services.json`.
- Local iPhone native config: `ios/Runner/GoogleService-Info.plist`.
- Generated Flutter defines: `config/firebase/android.json` and `ios.json`.
- All four files are ignored by Git and contain only public client options.
- Android Google Services plugin 4.6.0 is applied when its local config exists.
- iPhone's optional build phase copies its native config into the signed bundle;
  this copy/remove behavior was tested with isolated temporary files.

Prepared (NOT created yet) service-account draft named `qaabil-notifications` at
IAM & Admin → Service accounts → More actions → Create service account. Asked
for action-time approval to create it, grant only Firebase Cloud Messaging API
Admin, and bind a locally generated key through Google's public X.509 certificate
upload. The private key will remain in backend private storage. The public-key
upload path is documented by Google and avoids private-key browser downloads.

First Firebase-configured build runner exited 143 before successful completion.
Its remaining APK was verified to be the older unconfigured build, so it was not
installed/claimed as configured. Freed several GB by removing only regenerable
project intermediates, duplicate generated APK output and .dart_tool/flutter_build
cache. Kept source, client configs, stored preview artifacts and device app data.
Retry is running in /tmp/qaabil-firebase-configured-build.log. No real notifications
sent yet. Do not confuse the earlier generic native build success with this build.

### Configured Android registration verified

The configured build succeeded after cleaning regenerable project build cache.
Verified both native Android resources and Flutter kernel contained the expected
Qaabil Firebase project/app IDs. Installed it over the existing Waydroid app;
no duplicate app or new test account was created. Waydroid has Google Play
services and Play Store installed.

In the app, opened My Learning (second bottom tab) → streak card near the top →
scrolled to Reminder preferences → switched Mobile push reminders on → Save
preferences below the timezone selector → chose Allow in Android's centred
notification permission dialog. Firebase registration succeeded and one encrypted
Android device registration reached Laravel.

This live check exposed a lifecycle race: returning from permission triggered a
status refresh, which restored the previous OFF preference during registration.
Fixed by capturing pending preferences before awaits, preventing refresh during
save and discarding stale status reads by version. Added a lifecycle/save
regression test; both streak screen tests passed and affected Dart analysis was
clean. Rebuilt/reinstalled, repeated the opt-in save and independently checked the
backend: registered_devices=1, push_enabled=true. Email remained OFF. No device
token was printed and no real notification/email has been sent yet.

Current remaining handoff: the dedicated sender account draft is prepared but
not submitted. Explicit confirmation to create it, grant FCM-only permission and
bind a private backend key is pending. Actual send/receive testing must follow
that step; iPhone also still requires Apple Team/APNs credentials and native
signing/device testing. No production deployment has been performed.


### Completed sender setup and real Android test — November 29

This supersedes the pending-approval checkpoints above. The owner explicitly approved creating the sender.

1. In Google Cloud, opened IAM & Admin → Service accounts and created `qaabil-notifications`.
2. In its permissions step, selected only **Firebase Cloud Messaging API Admin**, leaving optional principals empty.
3. Generated the private RSA key and public X.509 certificate locally in protected backend storage.
4. Opened the sender account, selected the **Keys** tab near the top, then **Add key → Upload existing key**.
5. Chose **Paste existing key**, pasted only the public certificate, and clicked **Upload**. The key showed **Active**. Rotate before November 29, 2027 (Pakistan time).
6. Set local Laravel `FIREBASE_CREDENTIALS` to the private service-account JSON in `storage/app/private/firebase/` and cleared configuration cache. The JSON/private key never goes into Flutter, Git, chat or the public directory.
7. Built and installed the configured Android development APK over the existing app. Enabled Mobile push reminders in Reminder preferences and saved. Verified the encrypted registration and persistent opt-in.
8. Sent one real self-test to the sole registered local device while Qaabil was in the background. Android displayed the notification; tapping opened Your learning streak. Screenshots: `/tmp/qaabil-push-received.png`, `/tmp/qaabil-push-opened.png`.
9. Enabled the local scheduler using ignored `.ddev/config.streaks.yaml` with `php artisan schedule:work --no-interaction`. Supervisor confirmed it running. Local queue is synchronous, so no separate worker is needed locally.
10. DDEV restart changed HTTP to `http://127.0.0.1:32775`; restored Waydroid's port8080 tunnel to port32775 and verified catalogue HTTP200 and configured sender.

Final checks: 71 Flutter tests passed; analysis clean; 17 focused backend tests / 144 assertions passed, plus prior broader 52-test regression. The permission-dialog lifecycle/save race was fixed and regression-tested. Email remains off for the demo member; no email was sent.

Remaining: Apple Developer membership/sign-in and APNs credentials, iPhone signing/build/device verification, production private credential installation and scheduler/worker deployment. Apple sign-in is open for the owner. Firebase Spark remains free, billing not activated. No GitHub push or production deployment performed. Current local development APK includes Firebase; the previous production preview does not include this streak slice.

### December 2 real reminder command check

The actual `streaks:remind` command delivered both email (Gmail SMTP) and push (FCM) to the existing authorized local demo account. Re-running queued zero duplicates. Temporary eligible streak and email opt-in were restored to their original values, and temporary test rows removed. This confirms SMTP/FCM acceptance and the command's delivery/dedup path; inbox placement and fresh device display were not independently verified. No Android device was connected; prior Android display/tap verification remains November29.

The scheduler is running locally. Qaabil now uses HTTP32810/HTTPS32811 because another DDEV project occupies its former port32775. Android local reverse8080 should target32810. Apple membership is currently unavailable; iPhone APNs/build/testing remain pending. The online streak endpoint still returned404; see streak-preview-release.md before sharing the online preview.

## December 3 — device timezones and streak presentation

Android/iPhone clients read the OS timezone through qaabil/timezone (no GPS permission) and attach X-Timezone to API requests. Browser layouts and the member panel set a validated IANA timezone preference cookie from Intl.DateTimeFormat; My Streak also initializes it through Livewire on first display. Unknown/unsupported zones retain the fallback; legitimate OS aliases (for example Asia/Calcutta) are supported.

Migration 2026_12_03_000000_add_streak_timezone_source.php tracks device/manual/saved selection. Detection applies once, only before any quiz receipt; manual choices and existing active reminder accounts/established streaks are preserved. Timezone remains locked after the first recorded quiz, protecting credited calendar days. This is a timezone default, not geolocation or automatic timezone migration during travel.

Member My Streak: navy hero, matching statistic cards, daily progress, recent days, explanatory rules and reminder panels with icons. Dashboard/streak/profile/past-paper navigation have relevant icons; existing course/video icons retained. Streak settings also has an icon. Member view classes explicitly included in the shared panel Tailwind build.

Android streak page: navy hero, responsive best/freeze cards, section/setting icons, full-width save action and clearer timezone helper. Email uses the existing Qaabil navy/amber/serif identity, logo header, accessible table layout, CTA, reminder preferences and signed unsubscribe link. No new real email sent during this polish.

Android small push icon changed from generic book to a monochrome Q/lightbulb brand mark, retaining ic_stat_qaabil resource name. Android controls/tints small icons; full-colour website artwork is not automatically embedded in pushes. iOS uses the app icon (APNs/signing still pending). Zain's December2 APK keeps its original icon/design until replaced with a new build. These December3 source changes are local, not production-deployed.

Verification: 73 Flutter tests passed; flutter analyze clean; 36 backend tests/395 assertions passed including phone/browser timezone detection, manual/locked preservation, invalid values/aliases and existing quiz/timer behavior. Local metadata migration and Vite theme build passed; member page/sidebar visually reviewed in the browser. Native iOS compilation unavailable on Linux.

Final December3 checks: added regression for existing manual timezone migration backfill; final streak suite23tests/177assertions passed after combined37test/398assertion regression. Browser initialization now runs only for unset zones and never refills a saved form over unsaved edits. Both web themes visually reviewed. Version20261203 local x64debug APK built and saved at build/qaabil-preview/Qaabil-Development-Local.apk; Waydroid stopped itself/debugging offline, so installation and on-device visual review remain pending. No system repair, production deploy, or changes to Zain's December2 APK.

### Zain's email reference update

Implemented centered Qaabil logo, amber fire image and actual streak day count above the reminder, a Take a quiz CTA and responsive 14–15px footer with separated phone links. Actual current streak now passes from the delivery job into the mailable. Default message: Complete at least {remaining} {quiz_word} successfully to keep your {streak}-day streak going. Singular/plural follows the remaining target; passing criteria unchanged. Migration2026_12_03_000001_update_streak_reminder_copy replaces only the exact previous default in saved settings, retaining custom admin messages. Local only; deployment must apply migrations. Streak suite25tests/190assertions passed; unsent5day email visually checked at desktop and390pxphone. No real mail sent.

### December 6 production rollout

Backend commit2d48929 deployed with both December3 migrations, updated CSS, member UI/timezone defaults and branded email/fire asset. Sender Qaabil, Firebase readable under site user, sync queue and fifteen-minute reminder schedule verified. Public courses/logo/fire return200; member streak API returns401 without authentication. Protected pre-migration streak snapshot retained on server. Permission issue during cache rebuild was corrected; site restored from brief maintenance. One SMTP-accepted test email sent to the owner's confirmed account, labeled TEST/sample5day in subject; account data unchanged, inbox confirmation pending. New Android icon/phone timezone code still needs a new online APK. No mobile APK/source release performed here.

### Local glanceable header feedback

December6 local source adds a member-only website fire/count shortcut beside Dashboard, at compact widths, and in the member panel topbar. Common Android app header shows the current count inside a fire, with accessible48dp target; tapping opens Streak & reminders, not another large section. Count cached per authenticated token, coalesced and refreshed on grading/resume; stale sign-out responses cannot restore it. Zero is subdued; unavailable state is a dash, not a fabricated zero. Waydroid confirmed real0daycount and tapnavigation. Source is local only; onlineDec6APK remains priorversion. Phone/tablet layout and store-readiness details in client-tasks.md and store-readiness.md.
