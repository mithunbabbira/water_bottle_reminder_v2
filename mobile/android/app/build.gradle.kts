import java.security.KeyStore
import java.security.MessageDigest
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Use an external properties file or the existing, ignored android/key.properties.
val keystorePropertiesFile = providers.gradleProperty("smartBottleSigningProperties")
    .orNull?.let { rootProject.file(it) } ?: rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.isFile) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}
val uploadStore = keystoreProperties.getProperty("storeFile")?.let { file(it) }
val signingReady = uploadStore?.isFile == true &&
    listOf("keyAlias", "keyPassword", "storePassword").all {
        !keystoreProperties.getProperty(it).isNullOrBlank()
    }

// Fail before compiling a release if credentials are missing or belong to
// another app. This is the public upload certificate, not the Play signing key.
val verifyUploadKey = tasks.register("verifyUploadKey") {
    doLast {
        check(signingReady) { "Smart Bottle release requires the existing upload signing configuration." }
        val valid = runCatching {
            val store = KeyStore.getInstance(uploadStore!!, keystoreProperties.getProperty("storePassword").toCharArray())
            val alias = keystoreProperties.getProperty("keyAlias")
            val digest = MessageDigest.getInstance("SHA-256").digest(store.getCertificate(alias).encoded)
            store.isKeyEntry(alias) && digest.joinToString("") { "%02X".format(it) } ==
                "0625D315AB2AC1599DE90AD4816AECDAE6A8F42C42F7FE7208275B8CD7C42953"
        }.getOrDefault(false)
        check(valid) { "Could not verify the Smart Bottle upload certificate." }
    }
}
tasks.matching { it.name == "preReleaseBuild" }.configureEach { dependsOn(verifyUploadKey) }

android {
    namespace = "com.mithunbabbira.smartbottle"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.mithunbabbira.smartbottle"
        minSdk = maxOf(flutter.minSdkVersion, 24)
        // Play requires API 36 for new apps submitted after 31 Aug 2026.
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            storeFile = uploadStore
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
