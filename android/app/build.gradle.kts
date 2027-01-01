plugins { id("com.android.application"); id("org.jetbrains.kotlin.android") }

// The Swift and C halves are built first. See android/README.md. -Pnative and -Passets point at what came out.
val native = providers.gradleProperty("native").orNull ?: "${rootDir}/out/native"
val files = providers.gradleProperty("assets").orNull ?: "${rootDir}/out/assets"
val build = (providers.gradleProperty("buildNumber").orNull ?: "1").toInt()

android {
    namespace = "io.github.garrietta.reverie"
    compileSdk = 35
    defaultConfig {
        applicationId = "io.github.garrietta.reverie"
        minSdk = 33
        targetSdk = 35
        versionCode = build
        versionName = "0.1.$build"
        ndk { abiFilters += "arm64-v8a" }
    }
    // A development key that anyone can read, so that each test build installs over the last one. Not for a store.
    signingConfigs { create("dev") { storeFile = file("dev.keystore"); storePassword = "android"; keyAlias = "reverie-dev"; keyPassword = "android" } }
    buildTypes { release { isMinifyEnabled = false; signingConfig = signingConfigs["dev"] } }
    sourceSets["main"].jniLibs.srcDir(native)
    sourceSets["main"].assets.srcDir(files)
    compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
    kotlinOptions { jvmTarget = "17" }
    packaging { jniLibs { useLegacyPackaging = true } }   // A much smaller download for a little more space once installed
    buildFeatures { buildConfig = true }
}
dependencies {
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.window:window:1.3.0")
    implementation("androidx.window:window-java:1.3.0")
}
