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
subprojects {
    project.evaluationDependsOn(":app")
}

// file_picker 11.x only applies the Kotlin Gradle plugin when AGP < 9, expecting
// AGP 9 built-in Kotlin. Flutter 3.44 keeps android.builtInKotlin=false and only
// auto-applies KGP when the plugin build script text does not mention KGP.
// file_picker's build.gradle still contains that string behind a false conditional,
// so Kotlin sources never compile and FilePickerPlugin is missing from the jar.
// Force-apply KGP for Android library plugins that ship Kotlin sources without KGP,
// and pin Kotlin JVM target to 17 to match this app's Java compileOptions.
subprojects {
    pluginManager.withPlugin("com.android.library") {
        val hasKgp =
            pluginManager.hasPlugin("org.jetbrains.kotlin.android") ||
                pluginManager.hasPlugin("kotlin-android")
        val kotlinSrc = project.file("src/main/kotlin")
        val hasKotlinSources =
            kotlinSrc.isDirectory &&
                kotlinSrc.walkTopDown().any { it.isFile && it.extension == "kt" }
        if (hasKotlinSources && !hasKgp) {
            pluginManager.apply("org.jetbrains.kotlin.android")
        }
    }

    tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
        compilerOptions {
            jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
