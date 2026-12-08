# Streak preview — December 2, 2026

## Verification

Executed the normal `streaks:remind` command locally with a temporary eligible state for the existing authorized demo account only. Gmail SMTP and FCM both accepted delivery; both persisted sent markers. Repeating the command queued zero deliveries. Original account streak, opt-ins, and reminder time were restored in a finally block; temporary day/delivery test records removed. No quiz attempts or other accounts changed. This proves the command and transports, not inbox placement or fresh visible device receipt: no Android device was connected during this check. Prior November 29 Android background receipt/tap was visually verified.

DDEV scheduler is running; schedule:list confirms the command every fifteen minutes. Another local DDEV project now uses old port32775, so Qaabil's ignored mobile override uses HTTP32810 and HTTPS32811. Other project unchanged. If reconnecting Android, restore reverse port8080 to32810. Local SMTP still Gmail, queue sync.

## Online rollout required before client review

December2 unauthenticated GET https://qaabil.io/api/v1/member/streak returns404. Latest backend source is not yet deployed. Do not describe the online streak feature as ready or distribute this preview as fully working until backend rollout is verified.

1. Review and push latest backend/mobile source, excluding all private credentials/native local config and dotenv files.
2. Through the owner's usual SSH workflow, pull backend, install production dependencies, clear caches, apply migration2026_11_28_000000_create_learning_streaks.php, rebuild app caches.
3. Install the notification sender credential separately into protected storage outside the public directory; set FIREBASE_CREDENTIALS to its server path. Never commit or send it with the APK. Rotate before November29,2027 Pakistan time.
4. Verify production SMTP, scheduler cron every minute, and persistent worker if the queue is asynchronous. Confirm scheduler registration with schedule:list.
5. Confirm online member/streak requires authentication rather than404, then test a consenting member's login, quiz credit, preferences, and reminder delivery before sharing APK.

Apple Developer membership is currently unavailable (owner confirmed). iPhone configuration/code is prepared; APNs credentials, Mac signing/build and real iPhone tests remain pending. No Apple membership purchase, production deployment or GitHub push performed this slice.

## Verified APK

`build/qaabil-preview/Qaabil-Android-Preview-2026-12-02.apk` (59,430,588 bytes), Android version code20261202. API https://qaabil.io/api/v1; Firebase configured; ARMv7/ARM64/x86-64. Re-signed using existing dedicated Qaabil preview identity (Gradle output alone uses debug signer); certificate matches November28 preview. Verified signature, all3 libapp binaries' API/Firebase settings, absence of local demo credentials and private key markers. SHA256 `d5deedbbde709fdf16b4afe1c6ad5be5f35cce589d9b7010a5027bcaf80c5b97`; checksum alongside. Build succeeded326.7s. No fresh device installation in this slice because no device connected. Backend deployment remains required before testing online streaks.

## Updated December 6 Android preview

APK `build/qaabil-preview/Qaabil-Android-Preview-2026-12-06.apk`,59,446,972bytes,versionCode20261206,version1.0.0. Universal ARMv7/ARM64/x86-64, online https://qaabil.io/api/v1, Firebaseconfigured. Includes redesigned streak screen, native OS timezone default and Qaabil Q/lightbulb small notification icon. Dedicated preview signature matches December2, allowing in-place upgrade. Verified online configuration, native icon resource and absence of local/demo/private credentials. Analysis clean, releasebuild352.7s. SHA256 `31e45c715920fe97dac17f7952ac81baadd70179b9b944caa6b34ad9b201d4f0`; checksum alongside. Backend2d48929 and both December3 migrations deployed December6, superseding earlier404/deployment-pending notes. No fresh device installation in packaging slice. iPhone build/push still pending Apple setup.
