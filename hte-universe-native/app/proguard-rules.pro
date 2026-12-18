-keepattributes *Annotation*

# JNI symbols are resolved by their exact class and method names.
-keep class com.hightechentertainment.app.media.HteSonicNative { *; }

# Sherpa-ONNX uses JNI method names to bind the Kotlin API to native libraries.
-keep class com.k2fsa.sherpa.onnx.** { *; }
