# ML Kit finds its components by reflection (ComponentDiscovery): keep their no-argument constructors.
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
-keep class com.google.mlkit.**.*Registrar { <init>(); }
