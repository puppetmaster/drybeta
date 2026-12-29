plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "io.github.puppetmaster.drybeta"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // Définitif dès la première version publiée : le changer donnerait une autre application.
        applicationId = "io.github.puppetmaster.drybeta"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Clé de publication, donnée par l'environnement (.github/workflows/release.yml).
    // Sans elle : clé d'essai du dépôt, la même partout, pour qu'un APK d'essai remplace
    // le précédent. Elle est publique ; scripts/build-apk.sh refuse de publier avec.
    val keystore = System.getenv("DRYBETA_KEYSTORE")?.takeIf { it.isNotEmpty() }
    signingConfigs.create("essai") {
        storeFile = file("essai.keystore")
        storePassword = "drybeta-essai"
        keyAlias = "essai"
        keyPassword = "drybeta-essai"
    }
    if (keystore != null) {
        signingConfigs.create("publication") {
            storeFile = file(keystore)
            storePassword = System.getenv("DRYBETA_KEYSTORE_PASSWORD")
            keyAlias = System.getenv("DRYBETA_KEY_ALIAS")
            keyPassword = System.getenv("DRYBETA_KEY_PASSWORD")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (keystore != null) "publication" else "essai")
        }
    }
}

flutter {
    source = "../.."
}
