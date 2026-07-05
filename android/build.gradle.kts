import org.gradle.api.tasks.compile.JavaCompile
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
    val project = this
    val configureProject = {
        if (project.hasProperty("android")) {
            val android = project.extensions.getByName("android")
            try {
                // 1. Namespace Injection
                val getNamespace = android.javaClass.getMethod("getNamespace")
                val setNamespace = android.javaClass.getMethod("setNamespace", String::class.java)
                if (getNamespace.invoke(android) == null) {
                    setNamespace.invoke(android, "com.quizify.${project.name.replace("-", "_").replace(":", "")}")
                }

                // 2. JVM Target Alignment (Java - Reflection on Extension)
                val compileOptions = android.javaClass.getMethod("getCompileOptions").invoke(android)
                val javaVersion17 = org.gradle.api.JavaVersion.VERSION_17
                compileOptions.javaClass.getMethod("setSourceCompatibility", org.gradle.api.JavaVersion::class.java).invoke(compileOptions, javaVersion17)
                compileOptions.javaClass.getMethod("setTargetCompatibility", org.gradle.api.JavaVersion::class.java).invoke(compileOptions, javaVersion17)

                // 2b. Force SDK Versions (compileSdk, targetSdk, minSdk) for all subprojects
                val sdkVersion = 36
                val minSdkVer = 21
                try {
                    // Force compileSdk
                    val methods = android.javaClass.methods
                    methods.find { it.name == "setCompileSdk" }?.invoke(android, sdkVersion)
                        ?: methods.find { it.name == "setCompileSdkVersion" }?.invoke(android, sdkVersion)

                    // Force targetSdk and minSdk in defaultConfig
                    val defaultConfig = android.javaClass.getMethod("getDefaultConfig").invoke(android)
                    val configMethods = defaultConfig.javaClass.methods
                    
                    configMethods.find { it.name == "setTargetSdk" }?.invoke(defaultConfig, sdkVersion)
                        ?: configMethods.find { it.name == "setTargetSdkVersion" }?.invoke(defaultConfig, sdkVersion)
                        
                    configMethods.find { it.name == "setMinSdk" }?.invoke(defaultConfig, minSdkVer)
                        ?: configMethods.find { it.name == "setMinSdkVersion" }?.invoke(defaultConfig, minSdkVer)
                } catch (e: Exception) { }
            } catch (e: Exception) { }

            // 3. Manifest Cleanup (Remove legacy 'package' attribute for AGP 8.0+)
            val manifestFile = project.file("src/main/AndroidManifest.xml")
            if (manifestFile.exists()) {
                try {
                    val content = manifestFile.readText()
                    if (content.contains("package=")) {
                        val updatedContent = content.replace(Regex("""package="[^"]*""""), "")
                        manifestFile.writeText(updatedContent)
                    }
                } catch (e: Exception) { }
            }

            // 4. JVM Target Alignment (Kotlin - Task based)
            tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
                kotlinOptions {
                    jvmTarget = "17"
                }
            }
        }
    }

    if (project.state.executed) {
        configureProject()
    } else {
        project.afterEvaluate { configureProject() }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
