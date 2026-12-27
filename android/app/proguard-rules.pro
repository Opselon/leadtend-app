# LeadTend release rules. Flutter/R8 defaults cover the engine;
# keep plugin entry points referenced from the manifest.
-keep class io.flutter.** { *; }
# Flutter deferred-components references Play Core split-install classes
# that are not bundled (no deferred components in this app).
-dontwarn com.google.android.play.core.**
