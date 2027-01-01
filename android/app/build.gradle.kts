import java.util.Base64

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "de.jellydroid.app"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "de.jellydroid.app"
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // The same key as for the launcher, see the signing section of BUILDING.md in eletzaa/jellydroidtv
    val b64 = System.getenv("JELLYDROID_KEYSTORE_B64")?.trim()?.ifEmpty { null }
    val file = System.getenv("JELLYDROID_KEYSTORE")?.let { File(it) }
        ?: b64?.let { File(layout.buildDirectory.get().asFile, "jellydroid.keystore").apply { parentFile.mkdirs(); writeBytes(Base64.getMimeDecoder().decode(it)) } }
        ?: rootProject.file("signing/debug.keystore")
    if (file.exists()) signingConfigs.create("jellydroid") {
        storeFile = file
        storePassword = "android"
        keyAlias = "androiddebugkey"
        keyPassword = "android"
    }

    buildTypes {
        release { signingConfig = signingConfigs.findByName("jellydroid") ?: signingConfigs.getByName("debug") }
    }
}

kotlin {
    compilerOptions { jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17 }
}

flutter { source = "../.." }

dependencies {
    val media3 = "1.9.0"
    implementation("androidx.media3:media3-exoplayer:$media3")
    implementation("androidx.media3:media3-exoplayer-hls:$media3")
    implementation("androidx.media3:media3-session:$media3")
    // AC-3, DTS and TrueHD, which most phones cannot decode themselves
    implementation("org.jellyfin.media3:media3-ffmpeg-decoder:1.9.0+1")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
