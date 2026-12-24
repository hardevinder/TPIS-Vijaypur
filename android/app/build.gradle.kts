import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("com.google.gms.google-services")
    id("dev.flutter.flutter-gradle-plugin")
}

// Load key.properties from android/key.properties
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")

if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.pathseeker.international"

    // Required by newer plugins
    ndkVersion = "27.0.12077973"

    // Compile SDK does not reduce device support
    compileSdk = 36

    defaultConfig {
        applicationId = "com.pathseeker.international"

        // IMPORTANT:
        // Keep this explicit to avoid Play Console device support reduction.
        // Do NOT use flutter.minSdkVersion here if previous release was minSdk 21.
        minSdk = flutter.minSdkVersion

        targetSdk = 37

        // Both come from "version:" in pubspec.yaml.
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        multiDexEnabled = true

        // HyperSDK / Juspay client id
        // Reads from android/gradle.properties:
        // JUSPAY_CLIENT_ID=hdfcmaster
        val juspayClientId =
            (project.findProperty("JUSPAY_CLIENT_ID") as String?)?.trim()
                ?.takeIf { it.isNotEmpty() }
                ?: "hdfcmaster"

        manifestPlaceholders["juspay_client_id"] = juspayClientId
    }

    signingConfigs {
        create("release") {
            if (!keystorePropertiesFile.exists()) {
                throw GradleException(
                    "key.properties not found — please create android/key.properties with release signing info."
                )
            }

            val storeFilePath = keystoreProperties["storeFile"]?.toString()?.trim()
            val storePasswordVal = keystoreProperties["storePassword"]?.toString()
            val keyAliasVal = keystoreProperties["keyAlias"]?.toString()
            val keyPasswordVal = keystoreProperties["keyPassword"]?.toString()

            if (storeFilePath.isNullOrEmpty()) {
                throw GradleException("storeFile missing in key.properties for release signing.")
            }

            if (
                storePasswordVal.isNullOrEmpty() ||
                keyAliasVal.isNullOrEmpty() ||
                keyPasswordVal.isNullOrEmpty()
            ) {
                throw GradleException(
                    "key.properties must contain storePassword, keyPassword, and keyAlias."
                )
            }

            storeFile = file(storeFilePath)
            storePassword = storePasswordVal
            keyAlias = keyAliasVal
            keyPassword = keyPasswordVal
        }
    }

    buildTypes {
        getByName("debug") {
            isMinifyEnabled = false
            isShrinkResources = false
        }

        getByName("release") {
            signingConfig = signingConfigs.getByName("release")

            // Keep true for production release
            isMinifyEnabled = true
            isShrinkResources = true

            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    packaging {
        resources {
            excludes += setOf(
                "META-INF/DEPENDENCIES",
                "META-INF/NOTICE",
                "META-INF/NOTICE.txt",
                "META-INF/LICENSE",
                "META-INF/LICENSE.txt"
            )
        }

        jniLibs {
            useLegacyPackaging = false
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("androidx.multidex:multidex:2.0.1")

    // HyperSDK Android dependency
    implementation("in.juspay:hypersdk:2.1.16")

    // Java 8+ API desugaring
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.3")
}
