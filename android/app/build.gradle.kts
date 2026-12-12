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
        versionName = "0.1"
        // The Swift bridge is built for these two ABIs (android/build-bridge.sh).
        ndk { abiFilters += listOf("arm64-v8a", "x86_64") }
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    // The golden vectors the Swift engine wrote (android/bridge, coral-golden).
    sourceSets.named("androidTest") { assets.directories += "../../shared/golden" }
    // Key help text: CoralCore's key-help.json, the file iOS reads, copied in at build time.
    sourceSets.named("main") { assets.directories += "build/generated/keyhelp" }

    buildTypes {
        release {
            isMinifyEnabled = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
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
    implementation("androidx.activity:activity-compose:1.13.0")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.11.1")

    androidTestImplementation("androidx.test:runner:1.7.0")
    androidTestImplementation("androidx.test.ext:junit:1.3.0")
}
