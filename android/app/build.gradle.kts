import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "uy.recetas.recetas"
    // Health Connect (paquete health) pide compilar contra Android 37.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // ota_update usa APIs de Java nuevas en Android viejos.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "uy.recetas.recetas"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Health Connect necesita Android 8 o más (lo usa desde Android 9).
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Firma de las versiones que se reparten. Android solo acepta una
    // actualización si viene firmada con la MISMA clave que la instalada,
    // así que esta clave no se puede perder ni cambiar.
    // Se lee de android/key.properties (local, fuera de git) o de variables
    // de entorno (GitHub Actions). Sin ninguna de las dos, firma con debug.
    val propsFirma = Properties().apply {
        val archivo = rootProject.file("key.properties")
        if (archivo.exists()) archivo.inputStream().use { load(it) }
    }
    fun firma(clave: String, env: String): String? =
        propsFirma.getProperty(clave) ?: System.getenv(env)
    val archivoClave = firma("storeFile", "RECETAS_KEYSTORE_PATH")

    signingConfigs {
        if (archivoClave != null) {
            create("release") {
                storeFile = file(archivoClave)
                storePassword = firma("storePassword", "RECETAS_KEYSTORE_PASSWORD")
                keyAlias = firma("keyAlias", "RECETAS_KEY_ALIAS")
                keyPassword = firma("keyPassword", "RECETAS_KEY_PASSWORD")
            }
        }
    }

    // Dos sabores de la misma app (mismo paquete y misma clave de firma):
    //  - directo: el APK que se reparte por GitHub, con la actualización propia.
    //  - play:    el AAB para Play Store, sin actualización propia
    //             (src/play/AndroidManifest.xml saca el permiso de instalar).
    // `flutter run` y `flutter build` sin --flavor usan "directo"
    // (default-flavor en pubspec.yaml).
    flavorDimensions += "canal"
    productFlavors {
        create("directo") { dimension = "canal" }
        create("play") { dimension = "canal" }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
                ?: signingConfigs.getByName("debug")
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
