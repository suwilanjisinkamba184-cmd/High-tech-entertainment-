pluginManagement {
    repositories { google(); mavenCentral(); gradlePluginPortal() }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
        maven { url = uri("https://storage.googleapis.com/download.flutter.io") }
        maven { url = uri("../hte-universe-flutter-module/build/host/outputs/repo") }
        maven { url = uri("https://jitpack.io") }
    }
}
rootProject.name = "HTEUniverse"
include(":app")
