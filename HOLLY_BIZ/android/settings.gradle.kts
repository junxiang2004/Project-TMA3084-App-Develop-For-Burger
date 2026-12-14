pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.1.0" apply false
<<<<<<< HEAD
<<<<<<< HEAD
    // START: FlutterFire Configuration
<<<<<<< HEAD
    id("com.google.gms.google-services") version("4.3.15") apply false
=======
    id("com.google.gms.google-services") version("4.4.4") apply false
>>>>>>> b47decd86f0a946144aaaf058edaadd3a6a372fe
    // END: FlutterFire Configuration
=======
>>>>>>> 8fdca8da02186191a9600f79dce6f6037788262d
=======
    // START: FlutterFire Configuration
    id("com.google.gms.google-services") version("4.4.4") apply false
    // END: FlutterFire Configuration
>>>>>>> abd9f878a6c96e188c5eab6798b5f7fd0f843a5c
    id("org.jetbrains.kotlin.android") version "2.4.0" apply false
}

include(":app")
