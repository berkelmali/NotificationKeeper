plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "com.example.nksim"
    compileSdk = 36

    defaultConfig {
        // Some of what Notification Keeper does depends on which app it is:
        // ../../android/gradlew assembleDebug -PsimId=com.whatsapp
        applicationId = findProperty("simId")?.toString() ?: "com.example.nksim"
        minSdk = 26
        targetSdk = 36
        versionCode = 1
        versionName = "1.0"
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }
}
