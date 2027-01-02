import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("com.google.devtools.ksp")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing comes from android/key.properties when it exists. That file
// and the keystore it points to are gitignored; without them, release builds
// fall back to the debug key so `flutter build apk --release` still works.
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) FileInputStream(file).use { load(it) }
}
val hasReleaseKey = keystoreProperties.getProperty("storeFile") != null

// The Device Bridge's server comes from android/bridge.properties when it exists
// (see supabase/README.md). It is gitignored; a build without it has no bridge.
val bridgeProperties = Properties().apply {
    val file = rootProject.file("bridge.properties")
    if (file.exists()) FileInputStream(file).use { load(it) }
}
fun bridge(name: String): String = "\"" + bridgeProperties.getProperty(name).orEmpty().filter { it !in "\"\\\n " } + "\""

android {
    namespace = "com.example.notification_keeper.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
        freeCompilerArgs += listOf("-Xskip-metadata-version-check")
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.notification_keeper.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"

        buildConfigField("String", "BRIDGE_URL", bridge("supabase.url"))
        buildConfigField("String", "BRIDGE_KEY", bridge("supabase.key"))
        // What google-services.json would say, for the push that wakes a paired
        // phone. Without these Firebase stays switched off.
        for ((name, property) in listOf(
            "google_app_id" to "firebase.app", "google_api_key" to "firebase.key",
            "gcm_defaultSenderId" to "firebase.sender", "project_id" to "firebase.project",
        )) {
            bridgeProperties.getProperty(property)?.trim()?.ifEmpty { null }?.let { resValue("string", name, it) }
        }
    }

    buildFeatures {
        buildConfig = true
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    // Some plugins bring their x86_64 libraries even when the app itself is built
    // for phones only (--target-platform). An x86_64 device would then take the
    // APK for one of its own and find no Flutter in it.
    val platforms = (project.findProperty("target-platform") as String?)?.split(",")
    if (platforms != null && "android-x64" !in platforms) {
        packaging { jniLibs { excludes += "lib/x86_64/**" } }
    }

    // Nearly all of the APK is native libraries, for two kinds of processor.
    // Compressed, the download is half as large. Android unpacks the one kind the
    // phone needs, so installed it takes no more than both did unpacked.
    packaging { jniLibs { useLegacyPackaging = true } }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
        }
    }

    testOptions.unitTests {
        // The tests that run Android's own code need the app's texts and manifest.
        isIncludeAndroidResources = true
        // On a computer set to Turkish, "WINDOWS" in lower case is "wındows",
        // and a library these tests load does not find its own files.
        all {
            it.systemProperty("user.language", "en")
            it.maxParallelForks = (Runtime.getRuntime().availableProcessors() / 2).coerceIn(1, 4)
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    val room_version = "2.6.1"

    implementation("androidx.room:room-runtime:$room_version")
    ksp("androidx.room:room-compiler:$room_version")
    implementation("androidx.room:room-ktx:$room_version")
    implementation("com.google.code.gson:gson:2.10.1") // For serializing extras if needed

    // Merged from base.apk (com.example.fluter): WorkManager for RetentionWorker
    implementation("androidx.work:work-runtime-ktx:2.9.1")

    // Vault: fingerprint unlock through a Keystore key (BiometricGuard)
    implementation("androidx.biometric:biometric:1.1.0")

    // Device Bridge: only to wake the phone that receives (Push.kt)
    implementation("com.google.firebase:firebase-messaging:25.0.1")

    // Unit tests for the Kotlin layer (android/app/src/test). Robolectric runs
    // Android's own code on the computer: the real SQLite for the database
    // upgrades, real notifications for the listener.
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.16.1")
    testImplementation("androidx.work:work-testing:2.9.1")

    // The few things only a phone has, such as its Keystore (android/app/src/androidTest)
    androidTestImplementation("androidx.test:runner:1.6.2")
    androidTestImplementation("androidx.test.ext:junit:1.2.1")
}
