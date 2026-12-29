plugins { id("com.android.application") version "8.7.3"; id("org.jetbrains.kotlin.android") version "2.1.0" }
android { namespace="com.j"; compileSdk=35
 defaultConfig { applicationId="com.j"; minSdk=24; targetSdk=35; testInstrumentationRunner="androidx.test.runner.AndroidJUnitRunner" }
 compileOptions { sourceCompatibility=JavaVersion.VERSION_17; targetCompatibility=JavaVersion.VERSION_17 }
 kotlinOptions { jvmTarget="17" } }
dependencies { androidTestImplementation("androidx.test:runner:1.6.2"); androidTestImplementation("androidx.test.ext:junit:1.2.1") }
