# ML Kit text recognition: only the Latin model is bundled. The plugin
# refers to the Chinese, Devanagari, Japanese and Korean recognisers at
# compile time, so R8 must not fail on their missing classes.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
