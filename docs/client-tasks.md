# Client task tracker — December 6, 2026

| Request | Verified status |
| --- | --- |
| Email Qaabil logo | Deployed December6; larger68px logo implemented locally December7, not deployed |
| Email fire and actual streak days | Deployed; labeled sample preview sent once |
| Phone Qaabil push icon | In signed December6 online APK; source prepared, latest replacement on-device push-icon verification pending |
| Mobile email footer sizing | Deployed; desktop and390px browser preview checked |
| Reminder copy | Deployed; actual default update migration preserves custom admin text |
| Learning-objective heading sizing | Local mobile narrow screen now uses a compact accessible video action, leaving more title width; shared website objective header now keeps natural title height and moves the filter toolbar below until wide screens |
| Certificate full landscape/bigger logo/Copperplate-style title | Local: explicit A4 landscape, near-edge full-page frame, larger logo, embedded OFL Pinyon Script (Zain’s December7 replacement choice); rendered and checked, one-page regression passes |
| New freeze explanation | Local app+web copy uses live admin thresholds, says “per day”, “Streak Freeze”, protection without breaking, and “Lock in and do more”. Cap correctly describes stored balance; earning rules unchanged |
| ID-card scannable signup code | Local PDF decorative bars replaced with signup QR; website QR also points to member/register without a logo overlay. Rendered PDF QR decoded successfully to signup route |
| Native result Back to Course | Local code now exits player+introduction to originating course; regression suite passed |
| Native centred Retake Quiz | Local top and bottom actions centred |
| Native score sizing | Local ring percentage32px and responsive panel padding; phone/tablet200% tests pass |
| Website header streak feedback | Local fire/count shortcut beside Dashboard and member topbar; private count/member scope tested; deployment pending |
| App header fire/day count | Local cached indicator, live after grading/resume, no duplicate network fetches or stale sign-out count; Waydroid preview verified |

Current priority from owner: glanceable streak enhancements + mobile adaptation + store readiness. No pending item above is silently marked complete by adding store documentation. Deployment must use owner's EXACT sequence and normal php; no production mutation without the currently requested deployment scope.

Store readiness is BLOCKED pending owner legal identity/privacy contact/countries and a child-safe release design. Owner confirmed children under13 included; expects Zain's legal details tomorrow. See store-readiness.md for concrete findings. UI/testing work continues locally; don't describe the entire app as compliant or promise one-review approval.

December 6 remaining-sheet slice: 39 backend checks passed (37 streak/quiz + 2 document tests), 9 Flutter layout/state tests passed, analysis clean, local Vite build succeeded (Node version advisory only; no system upgrade). Certificate rendered with badge, actual embedded Cinzel confirmed, single A4 landscape page; /tmp/qaabil-certificate.pdf and /tmp/qaabil-id.pdf are unsaved-demo previews. Actual rasterized ID-card QR decoded via chillerlan to the local member signup URL. These newest source changes are NOT deployed and are not in the existing signed December6 online APK. New website heading styles compiled, but a fresh visual browser walkthrough of that header remains pending. Phone replacement push icon still requires a device notification check. Store blockers are separate and remain open.

December7 owner update: initial audience13+, under13 later; Qaabil LLC; admin@qaabil.academy; worldwide launch intent. Current18+ interim guards need adapting, so this is NOT yet an implemented13+ release. Certificate now uses the exact Pinyon Script supplied by Zain; preview /tmp/qaabil-certificate-pinyon.pdf and2documenttestsPASS. Freeze wording remains deliberately accurate about stored capacity rather than claiming a daily earning maximum.

December7 compliance follow-up:13+first-party learning now implemented (supersedes previous18+blanketguard). Under13blocked; teenexternalfeaturesremainrestrictedpendingregional/providerreview. Privacy/termsfallbacks QaabilLLC/admin@qaabil.academy, accountdeletion+pendinguploadcleanup, staffmoderation anddurablereports implementedLOCAL. No deploy or updatedonlineAPK. See current PROJECT_CONTEXT.md and docs/store-readiness.md; olddatednotesarehistorical.

December11 local follow-up: certificate logo/badge embedded directly (including stale-host URL resolution and missing-badge fallback); actual PDF image rendering verified. Reminder now includes “successfully by today”; migration preserves custom admin copy.30focusedbackendtests229assertionsPASS. Not deployed yet. See PROJECT_CONTEXT.md for current launch decisions superseding old13+notes above.

December12 checklist implementation: website2f4d17d deployed; registration DOB (13+ launch, under13 later), configurable daily freeze cap separately from stored cap, dashboard fire, dotted streak instructions, admin push details/status, larger ID portrait/Member since, native/web streak sharing and private PDF, rich push Qaabil image. Previous app quiz Back to Course/Retake/score and header streak indicator remain implemented. Website ID signup QR, certificate images, and updated reminder wording remain deployed. Android preview rebuild is in progress. Real phone push-image appearance and iPhone/APNs remain unverified; do not mark those as device-verified TRUE. FCM Android status icon is the bundled monochrome Qaabil Q; expanded rich image uses the full logo.
