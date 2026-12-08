# Qaabil mobile — current handoff

Updated 2026-12-07. Start here; read linked details only when needed to keep token use low.

## Scope and owner preferences

- Flutter: `/home/shaharyar/Projects/Flutter/qaabil_mobile`. Laravel: `/home/shaharyar/Projects/Laravel/qaabil`.
- Public browsing and MEMBER functionality only. Admin, moderator and quiz-builder tools stay on the website.
- Match Qaabil website design, navy/amber, light/dark, phone/tablet responsive layouts; playful touches subtle. Use “Course content”, not “Syllabus”.
- Trace actual Laravel routes/views/actions before adding app features. Use backend data, not placeholders.
- Be concise. Existing local demo accounts are authorized; do not create/delete real test accounts unnecessarily. Credentials belong outside docs/source/logs. Never delete a real account during tests.
- Tell owner about Waydroid/system errors BEFORE trying repairs. Normal starts/reconnects are allowed. Latest Waydroid attempt failed with D-Bus NoReply; do not repair it silently.
- Do not send real email/push unless specifically requested. Current test runs used isolated fixtures and fake mail only.
- Preserve uncommitted work in BOTH repositories. No commit/push/deployment in latest privacy slices.

## Mandatory production deployment preference

Use EXACTLY the owner's normal sequence when deployment is explicitly requested:
```bash
cd /home/qaabil.io/public_html
git pull origin main
composer install
php artisan migrate
php artisan app:optimize
```
Use normal `php`, NEVER an absolute PHP binary. Do not add maintenance mode, ownership/permission changes, flags or other server mutations without explaining and obtaining approval. Stop/report actual failures before extra server changes. Previous deployment caused a CSS403 through restrictive umask; repaired narrowly. Never carry private-backup umask into checkout. No production changes in current work.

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
