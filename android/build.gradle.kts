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

// Some plugins pin an old compileSdk in their own build script (file_picker
// 8.x and flutter_inappwebview_android 1.1.3 both say 34), while their
// dependencies now require 36 — flutter_plugin_android_lifecycle does — so the
// release build fails its AAR metadata check. Raise only those that lag, to
// Flutter 3.50's default. `finalizeDsl` is AGP's hook for exactly this: it runs
// before the module's DSL is locked, which a plain afterEvaluate under AGP 9
// cannot promise. Registered BEFORE the evaluationDependsOn block below, which
// can evaluate projects early; a callback added after that is "too late".
// Remove once those plugins build against 36 on their own (file_picker 12+
// does, but its API changed — the backup screens and their test use it).
subprojects {
    plugins.withId("com.android.library") {
        extensions.configure<com.android.build.api.variant.LibraryAndroidComponentsExtension> {
            finalizeDsl { android ->
                val compileSdk = android.compileSdk
                if (compileSdk != null && compileSdk < 36) {
                    android.compileSdk = 36
                }
            }
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
