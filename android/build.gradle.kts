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
// Older plugins still compile against SDK 34. Dependencies such as
// flutter_plugin_android_lifecycle now require compileSdk 36, so release
// builds fail the AAR metadata check unless every Android module matches.
subprojects {
    afterEvaluate {
        val android = extensions.findByName("android") ?: return@afterEvaluate
        val setter =
            android.javaClass.methods.firstOrNull { method ->
                method.name == "setCompileSdk" &&
                    method.parameterTypes.size == 1 &&
                    (method.parameterTypes[0] == Integer::class.java ||
                        method.parameterTypes[0] == Int::class.javaPrimitiveType)
            }
        setter?.invoke(android, 36)
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
