import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Chiave di firma della versione di rilascio: i dati stanno in
// android/key.properties, che resta solo sul PC (escluso da Git, vedi
// android/.gitignore) insieme al file della chiave. Senza, la versione di
// rilascio si firma con la chiave di prova e Gradle lo segnala.
val fileChiave = rootProject.file("key.properties")
val datiChiave = Properties().apply {
    if (fileChiave.exists()) FileInputStream(fileChiave).use { load(it) }
}

android {
    // Identificativo dell'app: non va più cambiato, o i telefoni la vedono
    // come un'app nuova e non accettano gli aggiornamenti.
    namespace = "it.locacele.diariopesca"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "it.locacele.diariopesca"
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
        create("release") {
            if (fileChiave.exists()) {
                keyAlias = datiChiave["keyAlias"] as String
                keyPassword = datiChiave["keyPassword"] as String
                storeFile = file(datiChiave["storeFile"] as String)
                storePassword = datiChiave["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (fileChiave.exists()) {
                signingConfigs.getByName("release")
            } else {
                logger.warn("android/key.properties assente: la versione di rilascio è firmata con la chiave di prova")
                signingConfigs.getByName("debug")
            }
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
