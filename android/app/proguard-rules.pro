# llama_flutter_android: native kod (JNI) bu sınıf ve işlevleri adıyla arar; adları değişmemeli.
-keep class kotlin.** { *; }
-keep class kotlinx.** { *; }
-keep class com.write4me.llama_flutter_android.** { *; }
-keepclassmembers class * {
    native <methods>;
}
-dontwarn kotlin.**
-dontwarn kotlinx.**
