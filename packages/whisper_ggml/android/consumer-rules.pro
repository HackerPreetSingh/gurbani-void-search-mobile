# whisper_ggml consumer rules — merged into the R8 configuration of every
# app that depends on this plugin.
#
# gurbani_voice_search: the ffmpeg-kit rules were removed together with the
# ffmpeg-kit dependency (see packages/whisper_ggml/PATCHES.md).

# Keep native method names for JNI registration.
-keepclasseswithmembernames class * {
    native <methods>;
}

-keepattributes *Annotation*
-keepattributes Signature
-keepattributes InnerClasses
