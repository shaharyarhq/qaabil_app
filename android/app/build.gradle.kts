import java.util.Properties
import java.util.Base64
import java.net.URI

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The native config lets Android initialize messaging when Flutter is not running.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

val productionSigning = Properties()
val productionSigningFile = rootProject.file("key.properties")
if (productionSigningFile.exists()) productionSigningFile.inputStream().use { productionSigning.load(it) }
val previewBuild = providers.environmentVariable("QAABIL_PREVIEW_BUILD").orNull == "true"
val productionApplicationId = providers.environmentVariable("QAABIL_APPLICATION_ID").orNull
val releaseRequested = gradle.startParameter.taskNames.any { it.contains("Release", ignoreCase = true) }
if (releaseRequested && !previewBuild) {
    val dartDefines = (project.findProperty("dart-defines") as? String).orEmpty().split(",").mapNotNull {
        runCatching { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }.getOrNull()
    }
    val apiBase = dartDefines.firstOrNull { it.startsWith("API_BASE_URL=") }?.substringAfter("=")
    require(apiBase != null && runCatching { val uri = URI(apiBase); uri.scheme == "https" && !uri.host.isNullOrBlank() && uri.userInfo == null }.getOrDefault(false)) {
        "Store builds require an HTTPS API_BASE_URL without embedded credentials."
    }
    require(!productionApplicationId.isNullOrBlank() && !productionApplicationId.startsWith("com.example.")) {
        "Set QAABIL_APPLICATION_ID to the registered production identifier before building for a store."
    }
    require(productionSigningFile.exists() && listOf("storeFile", "storePassword", "keyAlias", "keyPassword").all { !productionSigning.getProperty(it).isNullOrBlank() }) {
        "Production signing is required. Configure ignored android/key.properties; debug signing is allowed only with QAABIL_PREVIEW_BUILD=true for private previews."
    }
}

android {
    namespace = "com.example.qaabil_mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = productionApplicationId ?: "com.example.qaabil_mobile"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (productionSigningFile.exists()) {
            create("production") {
                storeFile = rootProject.file(productionSigning.getProperty("storeFile"))
                storePassword = productionSigning.getProperty("storePassword")
                keyAlias = productionSigning.getProperty("keyAlias")
                keyPassword = productionSigning.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (productionSigningFile.exists()) signingConfigs.getByName("production") else signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
