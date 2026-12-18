import com.android.build.api.dsl.ApplicationExtension
import java.io.FileInputStream
import java.util.Properties
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    // AGP 9 built-in Kotlin: kotlin-android plugin removed (CI runs #1/#2).
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing: android/key.properties is NEVER committed; CI writes
// it from the android-release environment secrets. Without it the
// release build FAILS (never falls back to debug signing). Debug and
// test builds do not need it.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
val releaseStoreFile = keystoreProperties.getProperty("storeFile")
    ?.let { rootProject.file(it) }

configure<ApplicationExtension> {
    namespace = "com.abybijo.folio"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.abybijo.folio"
        minSdk = 24
        targetSdk = 37
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storeFile = releaseStoreFile
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }

    buildTypes {
        debug {
            applicationIdSuffix = ".dev"
            versionNameSuffix = "-dev"
        }
        release {
            // R8 + resource shrinking (1.3.5 size pass). Flutter's
            // embedding ships consumer rules; proguard-rules.pro adds
            // only conservative keeps. Debug builds stay unminified.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            if (keystorePropertiesFile.exists()) {
                signingConfig = signingConfigs.getByName("release")
            } else if (System.getenv("FOLIO_TEST_RELEASE") == "1") {
                // CI test build only (user request 2026-12-18): release-mode
                // APK signed with the debug key so it can be installed and
                // tested. This is NOT a production release; the release
                // workflow never sets this and still fails without secrets.
                signingConfig = signingConfigs.getByName("debug")
            }
        }
    }
}

// Fail release packaging clearly when signing is not configured.
tasks.configureEach {
    if (name == "packageRelease" && !keystorePropertiesFile.exists() && System.getenv("FOLIO_TEST_RELEASE") != "1") {
        doFirst {
            throw GradleException(
                "Release signing not configured: android/key.properties is missing. " +
                "See docs/signing.md. Release builds never fall back to debug signing."
            )
        }
    }
}

flutter {
    source = "../.."
}

kotlin {
    compilerOptions {
        jvmTarget = JvmTarget.JVM_17
    }
}
