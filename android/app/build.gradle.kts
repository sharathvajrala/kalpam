import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Unity sanctum present (CI exported unity/kalpam-unity into android/unityLibrary).
val hasUnity = rootProject.file("unityLibrary/build.gradle").exists()

// Upload-key signing. android/key.properties and the keystore it points to
// live only on the release machine (or in CI secrets) and are never
// committed: see project-docs/SIGNING.md. Without them, release builds fall back to
// debug signing, which Play rejects, so nothing unsigned can ship by mistake.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.kalpamapp.kalpam"
    // flutter_local_notifications and androidx.core need API 37 to compile against.
    compileSdk = 37
    // Unity 6000.3 is built against NDK r27c.
    ndkVersion = if (hasUnity) "27.2.12479018" else flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications needs core library desugaring.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Play Console package (approved 27 Nov 2026). Never change after the first upload.
        applicationId = "com.kalpamapp.kalpam"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Unity 6000.3 needs API 25+.
        minSdk = if (hasUnity) maxOf(flutter.minSdkVersion, 25) else flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("upload") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("upload")
            } else {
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    if (hasUnity) {
        implementation(project(":unityLibrary"))
    } else {
        // Stand-in sanctum (no Unity export): flutter_embed_unity's plugin
        // still touches its UnityPlayer subclass when the activity attaches,
        // so without Unity's classes the app dies at launch
        // (NoClassDefFoundError). Ship the plugin's own Unity class jar; the
        // stand-in never creates a Unity view, so no native code is loaded.
        val unityPlugin = rootProject.findProject(":flutter_embed_unity_6000_0_android")
        if (unityPlugin != null) {
            implementation(fileTree(unityPlugin.projectDir.resolve("libs")) { include("*.jar") })
        }
    }
}

if (hasUnity) {
    android {
        // Unity's data is already compressed; do not compress it again.
        androidResources {
            val unityStreamingAssets = (project.findProperty("unityStreamingAssets") as? String)
                ?.split(",")?.map { it.trim() }?.filter { it.isNotEmpty() } ?: emptyList()
            noCompress += listOf(".unity3d", ".ress", ".resource", ".obb", ".bundle", ".unityexp") + unityStreamingAssets
            ignoreAssetsPattern = "!.svn:!.git:!.ds_store:!*.scc:!CVS:!thumbs.db:!picasa.ini:!*~"
        }
    }
}
