group = "dev.nesmin.shared_sqlite.http_sync"
version = "1.0-SNAPSHOT"

plugins {
    id("com.android.library")
}

android {
    namespace = "dev.nesmin.shared_sqlite.http_sync"

    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    sourceSets {
        getByName("main") {
            java.srcDir("src/main/kotlin")
        }
    }

    defaultConfig {
        minSdk = 26
        consumerProguardFiles("consumer-rules.pro")
    }
}

kotlin {
    compilerOptions {
        // Gives the generated Dart bindings the Kotlin parameter names.
        javaParameters = true
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    implementation(project(":shared_sqlite_android"))
    implementation("androidx.annotation:annotation:1.9.1")
    implementation("androidx.startup:startup-runtime:1.2.0")
    implementation("androidx.work:work-runtime:2.10.5")
}
