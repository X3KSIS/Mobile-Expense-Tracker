# ML Kit text recognition: only the Latin model is bundled. The plugin
# refers to the Chinese, Devanagari, Japanese and Korean recognisers at
# compile time, so R8 must not fail on their missing classes.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# ML Kit finds its parts by class name at run time (component registrars
# listed in the manifest, the bundled model's loader). Release builds
# shrink and rename classes, so without these the recognizer fails with a
# NullPointerException in getClass() and every receipt scan fails. Debug
# builds are not shrunk, which is why scanning worked there.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_bundled_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_common.** { *; }
-keep class com.google.firebase.components.** { *; }
-keep class * implements com.google.firebase.components.ComponentRegistrar { *; }
-keep class com.google_mlkit_commons.** { *; }
-keep class com.google_mlkit_text_recognition.** { *; }
