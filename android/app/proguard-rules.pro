# Google ML Kit Text Recognition rules for R8 / ProGuard in release builds
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.mlkit.**
-dontwarn com.google.android.gms.**

# ONNX Runtime Android rules for R8 / ProGuard (PaddleOCR offline)
-keep class ai.onnxruntime.** { *; }
-dontwarn ai.onnxruntime.**
