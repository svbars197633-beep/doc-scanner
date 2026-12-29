# ML Kit creates ComponentRegistrar classes by reflection
# (Class.getDeclaredConstructor().newInstance()). AGP 9 R8 full mode keeps the
# class named by `-keep class * implements ComponentRegistrar` but drops the
# no-arg constructor unless it is named explicitly. Without the constructor the
# registrar is discarded at startup, SharedPrefManager is never registered, and
# the document scanner fails as soon as it is opened.
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    <init>();
    *;
}

# The document scanner client and the ML Kit classes it looks up by type.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_document_scanner.** { *; }
-keep class com.google.android.gms.internal.mlkit_common.** { *; }
-keep class com.google.mlkit.vision.documentscanner.** { *; }

# Plugin activities and the method-channel entry points.
-keep class biz.cunning.cunning_document_scanner.** { *; }
