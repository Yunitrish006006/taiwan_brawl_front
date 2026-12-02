allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
// The pinned WebRTC plugin declares API 31 while its AndroidX dependencies require 34.
project(":flutter_webrtc").plugins.withId("com.android.library") {
    project(":flutter_webrtc").extensions.configure<com.android.build.api.variant.LibraryAndroidComponentsExtension> {
        finalizeDsl { it.compileSdk = 36 }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
