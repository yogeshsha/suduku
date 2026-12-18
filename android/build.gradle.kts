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

subprojects {
    // AGP 9.3.1's bundled Android Lint can crash during release builds with
    // NoSuchMethodError: java.util.List.removeLast() (CommentDetector) on
    // Gradle's JDK 17. That breaks lintVitalAnalyzeRelease for plugins such as
    // url_launcher_android even though the app itself is fine. Lint is a
    // static-analysis gate, not part of packaging, so skip lintVital tasks for
    // release builds across all Android subprojects.
    tasks.configureEach {
        if (name.startsWith("lintVital")) {
            enabled = false
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
