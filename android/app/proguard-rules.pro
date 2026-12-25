# ──────────────────────────────────────────────────────────────
# ProGuard / R8 rules for Moko (com.moko.app)
# ──────────────────────────────────────────────────────────────

# ── Video Player, Chewie & BetterPlayer (ExoPlayer & Media3) ───
-keep class com.google.android.exoplayer2.** { *; }
-keep class androidx.media3.** { *; }
-keep class io.flutter.plugins.videoplayer.** { *; }
-keep class com.brianegan.brianegan.** { *; }
-keep class com.jhomlala.better_player.** { *; }
-keep class androidx.media.** { *; }
-dontwarn com.google.android.exoplayer2.**
-dontwarn androidx.media3.**
-dontwarn androidx.media.**
-dontwarn com.jhomlala.better_player.**

# ── Keep JNI / Native methods for video rendering ─────────────
-keepclasseswithmembernames class * {
    native <methods>;
}

# ── OkHttp3 / Okio / Network ──────────────────────────────────
-keepattributes Signature
-keepattributes *Annotation*
-keepclassmembers class * extends okhttp3.Response { *; }
-keep class okhttp3.** { *; }
-keep class okio.** { *; }
-dontwarn okhttp3.**
-dontwarn okio.**

# ── Android WebKit & WebView Flutter ──────────────────────────
-keepclassmembers class * extends android.webkit.WebView {
    public *;
}
-keep class android.webkit.** { *; }
-keep class io.flutter.plugins.webviewflutter.** { *; }

# ── Wakelock ──────────────────────────────────────────────────
-keep class dev.fluttercommunity.plus.wakelock.** { *; }

# ── AndroidX WorkManager (Room-backed) ────────────────────────
-keep class androidx.work.** { *; }
-keep class androidx.room.** { *; }
-keepclassmembers class * extends androidx.room.RoomDatabase {
    <init>(...);
}

# ── AndroidX Startup ──────────────────────────────────────────
-keep class androidx.startup.** { *; }

# ── Google Mobile Ads (AdMob) ─────────────────────────────────
-keep class com.google.android.gms.ads.** { *; }
-keep class com.google.ads.** { *; }

# ── Firebase ──────────────────────────────────────────────────
-keep class com.google.firebase.** { *; }

# ── Flutter Engine & Plugins ──────────────────────────────────
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.embedding.** { *; }

# ── Anti-Mod & Security Notice ──────────────────────────────────
# MAU NGAPAIN BOT, LEBIH KUAT GW DARI ELO
-keep class com.moko.app.security.AntiTamper {
    public static final java.lang.String SECURITY_MSG;
}

# ── General safety & warnings suppression ─────────────────────
-dontwarn org.bouncycastle.**
-dontwarn org.conscrypt.**
-dontwarn org.openjsse.**
-dontwarn javax.annotation.**

# ── Google Play Core ──────────────────────────────────────────
-dontwarn com.google.android.play.core.splitcompat.SplitCompatApplication
-dontwarn com.google.android.play.core.splitinstall.SplitInstallException
-dontwarn com.google.android.play.core.splitinstall.SplitInstallManager
-dontwarn com.google.android.play.core.splitinstall.SplitInstallManagerFactory
-dontwarn com.google.android.play.core.splitinstall.SplitInstallRequest$Builder
-dontwarn com.google.android.play.core.splitinstall.SplitInstallRequest
-dontwarn com.google.android.play.core.splitinstall.SplitInstallSessionState
-dontwarn com.google.android.play.core.splitinstall.SplitInstallStateUpdatedListener
-dontwarn com.google.android.play.core.tasks.OnFailureListener
-dontwarn com.google.android.play.core.tasks.OnSuccessListener
-dontwarn com.google.android.play.core.tasks.Task

# --- tambahan 10135 ---
# MOKO 10135 — R8 keep rules.
# Plugin Flutter umumnya membawa consumer rules sendiri; file ini menjaga
# permukaan refleksi/JNI yang tidak selalu tercakup, supaya minify tidak
# memotong kelas yang dipanggil dari native/Dart/manifest.

# Flutter engine + registrasi plugin (GeneratedPluginRegistrant dipanggil
# refleksi oleh FlutterActivity).
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.**

# Aplikasi sendiri: MainActivity + kelas yang dirujuk manifest/widget.
-keep class com.moko.app.** { *; }

# fvp / libmdk: JNI callback dari native ke Java.
-keep class com.mediadevkit.** { *; }
-dontwarn com.mediadevkit.**

# OneSignal (notifikasi) + dependensi WorkManager/Room di bawahnya.
-keep class com.onesignal.** { *; }
-dontwarn com.onesignal.**
-keep class androidx.work.** { *; }
-keep class androidx.room.** { *; }
-dontwarn androidx.work.**
-dontwarn androidx.room.**

# Firebase + Google Play services (analytics, messaging, ads, sign-in).
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-keep class com.google.ads.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**
-dontwarn com.google.ads.**

# Home widget (Glance/AppWidget) — receiver dirujuk dari manifest.
-keep class androidx.glance.** { *; }
-keep class es.antonborri.home_widget.** { *; }
-dontwarn androidx.glance.**

# WebView (embed player + login) — JavascriptInterface dipanggil refleksi.
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}
-keep class androidx.webkit.** { *; }
-dontwarn androidx.webkit.**

# Kotlin coroutines/serialization metadata yang dibaca refleksi.
-keepattributes Signature, InnerClasses, EnclosingMethod
-keepattributes RuntimeVisibleAnnotations, RuntimeVisibleParameterAnnotations
-keep class kotlin.Metadata { *; }
-dontwarn kotlin.**
-dontwarn kotlinx.**

# sqflite / datastore native bridge.
-keep class com.tekartik.sqflite.** { *; }
-dontwarn com.tekartik.**
