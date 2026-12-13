# Qaabil mobile — current handoff

Updated 2026-12-08. Start here; read linked details only when needed to keep token use low.

## Scope and owner preferences

- Flutter: `/home/shaharyar/Projects/Flutter/qaabil_mobile`. Laravel: `/home/shaharyar/Projects/Laravel/qaabil`.
- Public browsing and MEMBER functionality only. Admin, moderator and quiz-builder tools stay on the website.
- Match Qaabil website design, navy/amber, light/dark, phone/tablet responsive layouts; playful touches subtle. Use “Course content”, not “Syllabus”.
- Trace actual Laravel routes/views/actions before adding app features. Use backend data, not placeholders.
- Be concise. Existing local demo accounts are authorized; do not create/delete real test accounts unnecessarily. Credentials belong outside docs/source/logs. Never delete a real account during tests.
- Tell owner about Waydroid/system errors BEFORE trying repairs. Normal starts/reconnects are allowed. Latest Waydroid attempt failed with D-Bus NoReply; do not repair it silently.
- Do not send real email/push unless specifically requested. Current test runs used isolated fixtures and fake mail only.
- Preserve uncommitted work in BOTH repositories. Latest privacy slices committed/pushed and deployed December8; preserve unrelated changes.

## Mandatory production deployment preference

Use EXACTLY the owner's normal sequence when deployment is explicitly requested:
```bash
cd /home/qaabil.io/public_html
git pull origin main
composer install
php artisan migrate
php artisan app:optimize
```
Use normal `php`, NEVER an absolute PHP binary. Do not add maintenance mode, ownership/permission changes, flags or other server mutations without explaining and obtaining approval. Stop/report actual failures before extra server changes. Previous deployment caused a CSS403 through restrictive umask; repaired narrowly. Never carry private-backup umask into checkout. December8 deployment used this normal sequence successfully.

## Implemented app features

- Public live catalogue, search/filter/sort/pagination and course overview; member course content, section/chapter/objective accordions, notes, video carousels/ratings and progress.
- Auth/session restore/sign-out, native password recovery, editable username/name/school/avatar. Owner-scoped API, encrypted local tokens, private temporary downloads and stale-response protection.
- My Learning overview/course progress; Past Papers filters/grouping/scores and PDF reports.
- YouTube/Bunny playback for eligible members, video detail/materials, reviews, reporting and author blocking.
- Video submissions: YouTube links and Bunny upload, searchable selects, file/inline preview, progress/cancel/retry, edit and delete. Existing video cleanup deletes owned managed Bunny assets/unreferenced attachments safely; never deletes videos from a member's own YouTube account.
- Native quizzes: all question families, server timers/locking, draft/resume, pending grading retry, historic results, animation/sound, centred Retake, Back to Course and responsive scores. File questions can be skipped for zero.
- Shared web/app streaks, configurable daily goal/extras/freezes, OS timezone default without GPS, email/push opt-in and unsubscribe. Existing freeze cap is STORED balance, not a separate daily earning cap. Copy reflects actual settings.
- Website/app glanceable fire/day count. Header refresh coalesces requests and rejects stale account results. Layout checks cover320/390/600/1024dp, both themes and200% text.

## Current launch/compliance decisions — IMPORTANT

Zain's latest instruction supersedes old history: initial audience13+, under13 support LATER. Legal publisher **Qaabil LLC**; privacy email **admin@qaabil.academy**; intended worldwide availability.

- `MemberPrivacy::learningAllowed`: teen13–17/adult. Unknown and under13 cannot use member features except identity/privacy/deletion/sign-out. Neutral age-range declaration, no exact DOB; self-service changes cannot bypass a stored restriction.
- `externalServicesAllowed`: ADULT ONLY as an interim precaution, NOT a claim that every provider legally requires18. Teen learning (notes, quizzes, progress, papers, streak counts) works; third-party playback, public submissions/reviews/avatar upload, AI sharing and reminders remain restricted pending provider/regional consent review. Web first-party learning routes also allowed; video previews hidden. Explain these limits honestly; do not call full worldwide13+ functionality/compliance complete.
- Unknown-age background streak refresh must NOT sign members out. `_refreshStreak` skips ineligible users. `age_restricted` API errors preserve sessions; genuine unauthorized errors still revoke local identity.
- All AI question types (hybrid, short answer, paragraph) require affirmative per-attempt Groq sharing consent AND adult eligibility. Both native and web submit/retry flows disclose sharing. Unconsented/ineligible written grading stays pending, never silently sends text. Error logs avoid raw provider messages.
- Firebase default data collection and messaging auto-init disabled on Android/iOS. Only eligible opted-in users register tokens; logout removes registration/disables token. Mac/iPhone/APNs verification NOT done.
- Native Profile → Delete account requires current password + DELETE confirmation. `/account-deletion` is the public dedicated web flow; UUID receipt has minimal status endpoint. Confirmation revokes tokens, web/Breezy sessions and reminders. `privacy:process-deletions` runs every minute via existing scheduler, removes active records/media and retries managed asset cleanup with encrypted temporary payload. Completed payload cleared. Own YouTube videos/backups/provider logs/email already delivered are not claimed erased. Existing admin direct-delete paths are NOT claimed to use this new member service.
- New public privacy/terms fallback pages use supplied legal identity/contact and actual data flows, preserve existing custom admin text, support dark/mobile layouts. LOCAL routes return200. Policy still needs actual backup/retention/operations and regional review before publication. Async question pending: backup retention and who handles admin@qaabil.academy requests.
- New REVIEWS are pending moderator approval. `Video::reviews()` exposes published only; `allReviews()` is for scoped own review/deletion and moderation. Legacy `approved` boolean semantics unchanged; new `moderation_status` is authoritative publication filter. Existing reviews migrated as published. Own pending review private and deletable; app shows status.
- Staff-only ReviewModeration and ContentReports pages in admin/moderator panels. Durable reports saved encrypted even if email alerts fail; staff can publish/remove reviews or remove reported content. No real report/email sent by agent. Staffing/response practice still owner responsibility.
- Default avatar is now first-party SVG, avoiding leaking member names to ui-avatars.com. Guest requests no longer send timezone headers needlessly. Public Get Access copy no longer claims contributions unlock approved videos.
- Android store builds refuse missing production identifier, HTTPS API config or production signing. `android/key.properties` is ignored. `QAABIL_PREVIEW_BUILD=true` permits PRIVATE preview fallback only; never use for store submission. Production Firebase identifier/config still must match final registered app.

## New backend migrations (local applied)

- `2026_12_06_000000_add_member_privacy_controls.php`: age/deletion fields and durable account_deletion_requests.
- `2026_12_07_000000_add_review_moderation_and_content_reports.php`: publication status and durable content reports.
- `2026_12_07_000001_track_managed_upload_ownership.php`: owner/time/pending markers for durable interrupted-upload cleanup.

Deploy backend BEFORE a refreshed APK. Old previews cannot bypass server restrictions and lack new onboarding; do not distribute outdated app/backend combinations.

## Spreadsheet / branding status

See `docs/client-tasks.md` for exact14-item status. Email first5 items deployed Dec6 except latest larger logo68px is LOCAL. PinyonScript-Regular is Zain's final chosen certificate font (replaces Copperplate/Cinzel); embedded OFL font, larger certificate logo, full A4 landscape frame, actual PDF rendered. `/tmp/qaabil-certificate-pinyon.pdf` is unsaved-demo preview. ID-card signup QR decoded successfully. Header/result/spacing changes local, not in old online APK. Freeze copy deliberately does not invent a3/day earning cap. Fresh website heading visual check and replacement notification-icon device check pending.

## Tooling, local runtime and release artifacts

- Flutter `/home/shaharyar/develop/flutter/bin/flutter`; use `--no-version-check` (SDK update check previously stalled). Do NOT run Flutter tests and builds concurrently.
- DDEV local HTTP32810 / HTTPS32811; ignored `.ddev/config.mobile.local.yaml`. Android reverse8080→32810. Another project uses old ports; do not alter it.
- Last Waydroid IP192.168.240.112:5555. Latest attempt D-Bus NoReply/STOPPED, no silent repairs. No new installed-app visual claim after failure.
- Last pushed mobile `e2b97f3`; backend `2d48929` (also last known deployed). Extensive current changes remain uncommitted; no automatic blanket staging.
- Current development APK `build/qaabil-preview/Qaabil-Development-Local.apk`, x64 debug, local API, version20261207. NOT for Zain/online. Final debug build24.1sec successful after explicit YouTube privacy mode; no current installation claim.
- Old signed online APK `build/qaabil-preview/Qaabil-Android-Preview-2026-12-06.apk` predates privacy/moderation/13+ changes. Preview signer private under `~/.local/share/qaabil-android-preview/`; never commit passwords/keys.
- Limited disk space ~2GB; remove only regenerable task build intermediates if required, never app data/source/private keys/backups. Do not reset devices to fix app installs.

## Verification and release limits

- FullFlutter89tests passed before final moderation-status UI; final12video/privacywidget tests passed; analysis clean and final debug APK compiled. Final combined backend97tests1075assertions PASS before ownership hardening; final19upload/resource tests227assertions PASS; actual staff publish/remove UI-action test12assertions PASS. Overlapping suites, do not add totals.
- Actual local privacy/terms/deletion routes200. Encrypted durable deletion retry tested; no real account deleted. Unsigned production store release correctly refused. iOS plist parsed with both Firebase defaults off; no iOS compilation/device claim.
- Still NOT store-submission-ready: backup retention/privacy handling details pending owner; worldwide regional consent/teen feature eligibility unresolved; production identifiers/signing/Firebase registration not finalized; Apple membership/APNs/Mac/iPhone and final privacy manifests/store declarations/screenshots/rating/prelaunch checks pending. No guaranteed first-review approval. Do not label all remaining work “just Apple”.

## Additional references

- `docs/store-readiness.md` — current blockers/evidence; older dated sections may be superseded by this handoff.
- `docs/client-tasks.md` — client spreadsheet status.
- `docs/streaks.md`, `docs/streak-preview-release.md`, `docs/member-api.md`, `docs/quiz-release.md` — feature/setup details.
- `docs/project-history-through-2026-12-07.md` — preserved full prior history; read only for historical detail, not current policy.

Latest upload hardening: Bunny owner marker registered beforestream, pending marker retained ifupload+immediatecleanupfail. Account deletion locksUser, includespendingowneduploads, andnewreview/upload writes serializeagainstdeletionflag. privacy:cleanup-uploads runs hourly and removes onlyoldunreferencedmanagedassets eligibleafter24h; no speculative erasure of legacyownerlessmarkerswithouttimestamps. Source migration skipsdanglinglegacyownerIDs. Newtest exercises actualuploadcontroller and bothfailurepaths withoutrealprovider/network. SourceAPI/CLIerrors generic. No additionalservercommandswereperformed.

Final evidence: analysisCLEAN, exactdevelopmentAPK24.1secSUCCESSandcopiedtopreviewpath. No newdeviceinstallationafterWaydroidfailure. Actualstaffpublish/removeactionsLivewiretestPASS12assertions. Updatedpolicy/terms/deletionlocalpagesHTTP200. Currenthandoffcondensedfrom399→~90lines, fullhistorypreservedunder docs/project-history-through-2026-12-07.md. No furtherindependentengineeringworkclaimedblockedonlybyApple: backup/opsfactsandregion/providerconsentreviewalsooutstanding.

## December8 release handoff (supersedes older local-only status above)

- Backend main cc0b9ff pushed and deployed successfully using the five normal commands. Three privacy/moderation/upload migrations applied, Composer and optimization completed. No permission/ownership/environment changes.
- Mobile main e7bce8d pushed. Signed universal ONLINE preview: `build/qaabil-preview/Qaabil-Android-Preview-2026-12-08.apk`, versionCode20261208, API https://qaabil.io/api/v1. Existing private preview signer preserved. SHA25677c99dd2a1ed5b665205734be06b4502647991814edb84425a9c9a6e570f5984. Signature, config, permissions and16KB alignment audits passed.
- Certificate font cache now created at request time under writable Laravel cache using BadgeCertificatePdf; two document tests/12assertions passed. Larger email logo/Pinyon certificate and current privacy controls included in deployment.
- User cancelled WhatsApp sending; will share APK themselves. No message or file sent. Store-readiness limitations above remain; this is a private testing build.

## December11 certificate/reminder fix (LOCAL, not deployed)

- Certificate logo/badge now embedded as local image data; stale full badge URLs resolve to bundled local images, missing/unsafe badge paths use gold badge fallback. No HTTP/TLS dependency. Public-root containment prevents traversal reads.
- Reminder default now “Complete at least {remaining} {quiz_word} successfully by today to keep your {streak}-day streak going.” New2026_12_11 migration updates only saved previous default, preserves custom messages and other settings, reversible/idempotent.
- Focused30backendtests229assertions PASS in cached PHP8.4 container with network disabled; includes image embedding/stale/missing/traversal cases and default/custom reminder migration. Demo PDF generated/rasterized; logo and badge visibly present. Preview /tmp/qaabil-certificate-check/certificate.pdf. Existing title font fell back to DejaVu Serif in isolated preview; no font change made in this slice.
- DDEV startup image build stalled; cancelled, no system repair. HostPHP8.3 cannot run project dependencies; used cached qaabil PHP8.4 image with SQLite in-memory tests. No production changes, email or push sent; no app rebuild needed for server-side fixes.

## December12 push and APK

- Backend certificate/reminder fixes committed a35da6c and pushed to qaabil web main. Production server NOT deployed in this task; run owner's exact five-command sequence before expecting live results. Tests from December11:30/229 assertions, visual PDF images.
- Fresh online preview APK `build/qaabil-preview/Qaabil-Android-Preview-2026-12-12.apk` built from mobile e7bce8d, versionCode20261212, production API, existing preview signing certificate verified same as Dec8. No new Flutter feature code; backend changes need server deploy, not APK. Mobile generated Gradle report deliberately unstaged.

## December12 production deployment

- User requested deploy. Production reached via SSH password dialog; followed exact normal sequence: `git pull origin main`, `composer install`, `php artisan migrate` (interactive Yes), `php artisan app:optimize`. All succeeded. Production HEAD a35da6c, reminder saved default contains “by today”; public courses and logo HTTP200. Existing server untracked caches/.htaccess preserved. SSH control connection closed. No other production mutation.

## December12 checklist work in progress (LOCAL, not pushed/deployed)

- User clarified that initial launch remains13+; under13 accounts/courses later. Current code changes add DOB at web registration and existing-member web/app safety gate, derive age band, and retain under13 protected mode. Backend migration adds nullable date_of_birth. Privacy/terms text adjusted. API and app gate are coordinated; old preview APK must not be paired with a DOB-only deployed API without compatibility handling.
- Other local changes: dashboard streak fire artwork, dotted web streak instructions, admin push explanation/status, larger member ID photo and Member since date. These are uncommitted and untested visually; do not claim deployed. Backend focused15tests168assertions pass; Flutter privacy gate4tests and analysis pass. Existing old user accounts keep stored age band until DOB collected.
- Still outstanding from sheet: phone notification icon verification, freeze daily earning rule/copy, final ID-card visual QA, streak share/PDF, full DOB registration tests and migration compatibility, further device checks. Do not deploy or push current partial slice until coordinated and tested.

## December12 Phase 5/6 checklist completion (supersedes earlier pending list)

- Website commit 2f4d17d pushed and deployed with exact normal sequence; production migration adds nullable member DOB. Initial registration uses DOB and derives 13–17/18+ privacy band; under13 remains blocked until child courses/safeguards are ready. Existing app age-band POST remains accepted for preview compatibility. Existing members can provide DOB at privacy gate. Privacy/terms disclosures updated.
- Streak freeze earning now has a separately configurable per-day cap (default3) and stored cap (default3). Old days without new field use default3; website/app copy reflects both values.
- Website streak dashboard displays fire art; instructions are bullets; admin page explains push config/status. FCM includes HTTPS Qaabil logo image in rich notification; Android status icon remains monochrome Qaabil Q. Device appearance remains unverified due ADB local listener error; no system repairs attempted. iOS/APNs still needs real device/developer credentials.
- ID card image circle enlarged, Member since follows Issued; rendered sample PDF visually checked. Streak PDF is private on web and API, includes name/day/best/freezes/today/timezone; website has sharing + PDF download, app has native share sheet for text/PDF and PDF open. Sample PDF visual check passed. Native share_plus13.3.1 added; iOS minimum already15.
- Backend focused45tests/385assertions plus final private web/API PDF tests passed; Flutter89tests and analysis clean. Vite build succeeded despite Node advisory. Live website registration/CSS/logo assets HTTP200, commit2f4d17d. APK build/signature verification pending at time of this note. No claim of App Store readiness or device push verification.
- Final online testing APK built successfully with versionCode2026121201: `build/qaabil-preview/Qaabil-Android-Preview-2026-12-12-Phase56.apk` (60,364,532 bytes; SHA256 853815471af36695da2ebd0ee25c473eeb6bae0701ed78bdf0a69c14e0aab1f0). Existing private preview signing certificate matched December8/12 previews. All3 Android ABIs contain live API and streak PDF endpoint; no DDEV/localhost8080 URL. Qaabil status icon present in Android resources. Current build remains testing-only with preview application ID; no iPhone build/device claim.

## December13 admin assistant (local backend)

- Laravel `/home/shaharyar/Projects/Laravel/qaabil`: Filament Shield 4.3.1 added to Filament5 admin; Spatie roles reused. New `admin_assistant` role migration has no default permissions. Super admins can assign roles in Shield UI and assign that role to users through existing Users form. Assistant panel access is limited by a content-resource allowlist plus Shield View/ViewAny/Create/Update grants; no delete, users, moderators, videos, settings, roles, or backups. Existing super admins retain access. Notes are attached to course/section/chapter/objective content, not a separate admin resource. Content changes may be immediately visible; no draft approval workflow was added.
- Admin assistant HTTP tests cover dashboard200, Questions list/create200 with role permission, Questions403 after revocation, Users/Roles403, and super-admin Roles list/edit200. Final focused assistant suite3 tests/41 assertions PASS after removing duplicate nested choices. Full backend suite has 5 incomplete-fixture errors (missing `settings`, `notifications`, etc.) and 4 risky quiz tests; do not claim full pass. DDEV image build stalled and was stopped; no system repair. Backend commit `e8d30e0` pushed and DEPLOYED using owner's exact normal sequence on December13. Live read-only checks: new role exists with zero permissions/zero users, Shield plugin registered, seven distinct content choices, simulated assistant defaults deny privileged areas, existing superadmin retains access; guest Roles URL redirects to admin login; public home200. Real assistant browser login not tested because no account was created. Generated Android Gradle report remains unstaged.
