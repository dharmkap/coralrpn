import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.plugin.compose")
}

android {
    namespace = "com.coralrpn.calculator"
    // Compose 1.13 needs Android 17 QPR2 (API 37.2) to compile against.
    compileSdk {
        version = release(37) { minorApiLevel = 2 }
    }

    defaultConfig {
        applicationId = "com.coralrpn.calculator"
        minSdk = 26
        targetSdk = 36
        versionCode = 1
        versionName = "0.6.5"
        // The Swift bridge is built for these two ABIs (android/build-bridge.sh).
        ndk { abiFilters += listOf("arm64-v8a", "x86_64") }
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    // The golden vectors the Swift engine wrote (android/bridge, coral-golden).
    sourceSets.named("androidTest") { assets.directories += "../../shared/golden" }
    // Key help text: CoralCore's key-help.json, the file iOS reads, copied in at build time.
    sourceSets.named("main") { assets.directories += "build/generated/keyhelp" }

    // The Play upload key lives outside the repo; without it, release builds are unsigned.
    val upload = File(System.getProperty("user.home"), ".coral/upload-keystore.properties")
    if (upload.exists()) {
        val p = Properties().apply { upload.inputStream().use { load(it) } }
        signingConfigs.create("upload") {
            storeFile = File(p.getProperty("storeFile"))
            storePassword = p.getProperty("storePassword")
            keyAlias = p.getProperty("keyAlias")
            keyPassword = p.getProperty("keyPassword")
        }
    }
    buildTypes {
        release {
            signingConfigs.findByName("upload")?.let { signingConfig = it }
            isMinifyEnabled = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
    buildFeatures { compose = true }
}

val copyKeyHelp by tasks.registering(Copy::class) {
    from("../../Packages/CoralCore/Sources/CoralEngine/Help/key-help.json")
    into(layout.buildDirectory.dir("generated/keyhelp"))
}
tasks.named("preBuild") { dependsOn(copyKeyHelp) }

dependencies {
    implementation(platform("androidx.compose:compose-bom:2026.12.00"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    // The math scanner's text recognition, through Google Play services (the model is downloaded on the device).
    implementation("com.google.android.gms:play-services-mlkit-text-recognition:19.0.2")
    implementation("com.google.mlkit:genai-prompt:1.0.0")
    implementation("androidx.activity:activity-compose:1.13.0")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.11.1")

    androidTestImplementation("androidx.test:runner:1.7.0")
    androidTestImplementation("androidx.test.ext:junit:1.3.0")
}
