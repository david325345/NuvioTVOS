// CS3Bridge: a stand-in of Jetpack Compose for the engine (copied into SkyStream's engine build by
// engine.yml, included by patch 07). Compose's own runtime composes an extension's screen; this module
// stands in for the rest (ui, foundation, material3, animation, activity-compose) with the same
// signatures, and backs each node with the Android stand-in views the engine's screens already read.
plugins {
    kotlin("jvm")
    // Compose's compiler, as Kotlin ships it (the engine's Kotlin is 2.4.0).
    id("org.jetbrains.kotlin.plugin.compose") version "2.4.0"
}

// Android classes the stand-in calls that the engine's Android stand-ins only get later in its build (framework-gen
// writes them whole from Android's own, Bitmap among them): compiled against here, never shipped.
val framework: SourceSet by sourceSets.creating

dependencies {
    // The runtime CloudStream's app builds with (Compose Multiplatform 1.12.0 is androidx's 1.12.0 on the JVM): the
    // androidx artifact itself, as JetBrains' only adds one of the same name and no classes.
    api("androidx.compose.runtime:runtime-desktop:1.12.0")
    compileOnly(project(":android-stubs"))
    compileOnly(framework.output)
}
