-keepattributes *Annotation*

# ElevenLabs Conversational AI SDK
-keep class io.elevenlabs.** { *; }
-keep class io.livekit.** { *; }
-keepattributes *Annotation*

# JNI symbols are resolved by their exact class and method names.
-keep class com.hightechentertainment.app.media.HteSonicNative { *; }
