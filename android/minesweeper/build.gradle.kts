plugins {
    id("com.android.dynamic-feature")
}

android {
    namespace = "com.yunitrish.taiwanbrawl.minesweeper"
    compileSdk = 36
    defaultConfig { minSdk = 24 }

    buildTypes.configureEach {
        sourceSets.getByName(name).jniLibs.srcDir(
            layout.buildDirectory.dir("intermediates/flutter/$name/deferred_libs").get().asFile
        )
    }
}

// Flutter writes the loading-unit libraries into this module while compiling the app.
androidComponents.onVariants { variant ->
    val name = variant.name.replaceFirstChar { it.uppercase() }
    tasks.matching { it.name == "merge${name}JniLibFolders" }.configureEach {
        dependsOn(":app:compileFlutterBuild$name")
    }
}

dependencies {
    implementation(project(":app"))
}
