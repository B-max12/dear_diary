package com.yourname.deardiary

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.util.zip.ZipFile

/**
 * Native Android channel backing Dear Diary's website-channel updater.
 *
 * Security & data-preservation guarantees:
 * - Reads actual installed versionCode, package ID, signing certificate SHA-256,
 *   installed APK ABI, device supported ABIs, and SDK level directly from Android.
 * - Verifies downloaded APK package ID, strictly increasing versionCode, matching
 *   signing certificate(s), and compatible ABI on disk BEFORE opening Android's
 *   explicit package installer confirmation UI.
 * - NEVER triggers uninstall, NEVER clears app data, and NEVER installs silently.
 */
object WebsiteUpdaterPlugin {
  const val CHANNEL_NAME = "com.yourname.deardiary/website_updater"
  private const val DAILY_CHECK_JOB_ID = 70101
  private const val PREFS_NAME = "FlutterSharedPreferences"
  private const val PREF_BACKGROUND_DUE_MS = "flutter.dear_diary.updater.bg_due_ms.v1"

  fun register(context: Context, messenger: BinaryMessenger) {
    val appContext = context.applicationContext
    MethodChannel(messenger, CHANNEL_NAME).setMethodCallHandler { call, result ->
      handleCall(appContext, context, call, result)
    }
  }

  private fun handleCall(
    appContext: Context,
    activityContext: Context,
    call: MethodCall,
    result: MethodChannel.Result
  ) {
    try {
      when (call.method) {
        "getInstalledAppInfo" -> {
          result.success(buildInstalledAppInfo(appContext))
        }

        "getInstalledSigningSha256" -> {
          val certs = getInstalledSigningCertSha256s(appContext)
          result.success(certs.firstOrNull())
        }

        "getUpdateCacheDir" -> {
          val dir = getUpdatesDir(appContext)
          result.success(dir.canonicalPath)
        }

        "launchApkInstaller" -> {
          val filePath = call.argument<String>("filePath")
          val expectedPkg = call.argument<String?>("packageId")
          val expectedCert = call.argument<String?>("expectedSigningSha256")
          val minVersionCodeNum = call.argument<Number?>("minVersionCode")
          val outcome = verifyAndLaunchApkInstaller(
            appContext = appContext,
            activityContext = activityContext,
            filePath = filePath,
            expectedPackageId = expectedPkg,
            expectedSigningSha256 = expectedCert,
            minVersionCode = minVersionCodeNum?.toLong()
          )
          result.success(outcome)
        }

        "scheduleUniqueDailyCheck" -> {
          val intervalHours = (call.argument<Number?>("intervalHours")?.toLong() ?: 24L)
            .coerceAtLeast(1L)
          val requiresNetwork = call.argument<Boolean?>("requiresNetwork") ?: true
          scheduleDailyCheckJob(appContext, intervalHours, requiresNetwork)
          result.success(null)
        }

        "cancelUniqueDailyCheck" -> {
          cancelDailyCheckJob(appContext)
          result.success(null)
        }

        else -> result.notImplemented()
      }
    } catch (e: Exception) {
      result.error("UPDATER_ERROR", e.message ?: "Unexpected updater error", null)
    }
  }

  private fun getUpdatesDir(context: Context): File {
    val dir = File(context.cacheDir, "updates")
    if (!dir.exists()) {
      dir.mkdirs()
    }
    return dir
  }

  private fun buildInstalledAppInfo(context: Context): Map<String, Any?> {
    val pkgInfo = getInstalledPackageInfo(context)
    val certs = extractSigningCertSha256s(pkgInfo)
    val versionCode = extractLongVersionCode(pkgInfo)
    val installedAbi = detectInstalledApkAbi(context)
    val supportedAbis = Build.SUPPORTED_ABIS?.toList() ?: emptyList()

    return mapOf(
      "packageId" to context.packageName,
      "versionName" to (pkgInfo.versionName ?: ""),
      "versionCode" to versionCode,
      "signingCertSha256" to (certs.firstOrNull() ?: ""),
      "signingCertSha256s" to certs.toList(),
      "installedAbi" to installedAbi,
      "supportedAbis" to supportedAbis,
      "sdkInt" to Build.VERSION.SDK_INT
    )
  }

  private fun getInstalledSigningCertSha256s(context: Context): Set<String> {
    val pkgInfo = getInstalledPackageInfo(context)
    return extractSigningCertSha256s(pkgInfo)
  }

  private fun getInstalledPackageInfo(context: Context): PackageInfo {
    val pm = context.packageManager
    return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
      pm.getPackageInfo(
        context.packageName,
        PackageManager.PackageInfoFlags.of(PackageManager.GET_SIGNING_CERTIFICATES.toLong())
      )
    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
      @Suppress("DEPRECATION")
      pm.getPackageInfo(context.packageName, PackageManager.GET_SIGNING_CERTIFICATES)
    } else {
      @Suppress("DEPRECATION")
      pm.getPackageInfo(context.packageName, PackageManager.GET_SIGNATURES)
    }
  }

  private fun getArchivePackageInfo(pm: PackageManager, apkPath: String): PackageInfo? {
    var info: PackageInfo? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
      pm.getPackageArchiveInfo(
        apkPath,
        PackageManager.PackageInfoFlags.of(PackageManager.GET_SIGNING_CERTIFICATES.toLong())
      )
    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
      @Suppress("DEPRECATION")
      pm.getPackageArchiveInfo(apkPath, PackageManager.GET_SIGNING_CERTIFICATES)
    } else {
      @Suppress("DEPRECATION")
      pm.getPackageArchiveInfo(apkPath, PackageManager.GET_SIGNATURES)
    }

    // Some Android OEMs return empty signingInfo on archive queries with
    // GET_SIGNING_CERTIFICATES alone; fall back to legacy GET_SIGNATURES query.
    if (info != null && extractSigningCertSha256s(info).isEmpty()) {
      val legacyInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        @Suppress("DEPRECATION")
        pm.getPackageArchiveInfo(
          apkPath,
          PackageManager.PackageInfoFlags.of(PackageManager.GET_SIGNATURES.toLong())
        )
      } else {
        @Suppress("DEPRECATION")
        pm.getPackageArchiveInfo(apkPath, PackageManager.GET_SIGNATURES)
      }
      if (legacyInfo != null && extractSigningCertSha256s(legacyInfo).isNotEmpty()) {
        info = legacyInfo
      }
    }
    return info
  }

  private fun extractLongVersionCode(info: PackageInfo): Long {
    return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
      info.longVersionCode
    } else {
      @Suppress("DEPRECATION")
      info.versionCode.toLong()
    }
  }

  private fun extractSigningCertSha256s(info: PackageInfo): Set<String> {
    val result = LinkedHashSet<String>()
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
      val signingInfo = info.signingInfo
      if (signingInfo != null) {
        val signers = if (signingInfo.hasMultipleSigners()) {
          signingInfo.apkContentsSigners
        } else {
          signingInfo.apkContentsSigners ?: signingInfo.signingCertificateHistory
        }
        signers?.forEach { sig ->
          result.add(sha256Hex(sig.toByteArray()))
        }
      }
    }
    if (result.isEmpty()) {
      @Suppress("DEPRECATION")
      info.signatures?.forEach { sig ->
        result.add(sha256Hex(sig.toByteArray()))
      }
    }
    return result
  }

  private fun sha256Hex(bytes: ByteArray): String {
    val digest = MessageDigest.getInstance("SHA-256").digest(bytes)
    val sb = StringBuilder(digest.size * 2)
    for (b in digest) {
      sb.append(String.format("%02x", b))
    }
    return sb.toString()
  }

  /**
   * Detects the actual installed APK architecture by inspecting the installed
   * APK's Flutter runtime native libraries (`lib/<abi>/libapp.so` / `libflutter.so`).
   * Distinguishes `"universal"` (multiple Flutter ABIs) from split APKs
   * (`"arm64-v8a"`, `"armeabi-v7a"`, `"x86_64"`).
   */
  private fun detectInstalledApkAbi(context: Context): String {
    val paths = mutableListOf<String>()
    val appInfo = context.applicationInfo
    if (!appInfo.sourceDir.isNullOrEmpty()) {
      paths.add(appInfo.sourceDir)
    }
    appInfo.splitSourceDirs?.forEach { split ->
      if (!split.isNullOrEmpty()) paths.add(split)
    }

    val flutterAbis = LinkedHashSet<String>()
    for (apkPath in paths) {
      flutterAbis.addAll(extractFlutterAbisFromApk(apkPath))
    }

    return when {
      flutterAbis.size > 1 -> "universal"
      flutterAbis.size == 1 -> flutterAbis.first()
      else -> "universal"
    }
  }

  private fun extractFlutterAbisFromApk(apkPath: String): Set<String> {
    val abis = LinkedHashSet<String>()
    try {
      ZipFile(apkPath).use { zip ->
        val entries = zip.entries()
        while (entries.hasMoreElements()) {
          val name = entries.nextElement().name
          if (name.startsWith("lib/") &&
            (name.endsWith("/libapp.so") || name.endsWith("/libflutter.so"))
          ) {
            val parts = name.split('/')
            if (parts.size == 3 && parts[1].isNotEmpty()) {
              abis.add(parts[1])
            }
          }
        }
      }
    } catch (_: Exception) {
      // Ignore unreadable zip entries and fall back gracefully.
    }
    return abis
  }

  private fun verifyAndLaunchApkInstaller(
    appContext: Context,
    activityContext: Context,
    filePath: String?,
    expectedPackageId: String?,
    expectedSigningSha256: String?,
    minVersionCode: Long?
  ): String {
    if (filePath.isNullOrBlank()) return "invalid_apk"

    val updatesDir = getUpdatesDir(appContext).canonicalFile
    val apkFile = File(filePath).canonicalFile
    val updatesPrefix = updatesDir.path + File.separator
    if (!apkFile.exists() || !apkFile.isFile || !apkFile.path.startsWith(updatesPrefix)) {
      return "invalid_apk"
    }

    val pm = appContext.packageManager
    val archiveInfo = getArchivePackageInfo(pm, apkFile.path)
    if (archiveInfo == null) {
      apkFile.delete()
      return "invalid_apk"
    }

    // 1. Verify exact package ID matches this installed app (in-place upgrade only).
    val installedPkg = appContext.packageName
    if (archiveInfo.packageName != installedPkg ||
      (!expectedPackageId.isNullOrBlank() && archiveInfo.packageName != expectedPackageId.trim())
    ) {
      apkFile.delete()
      return "package_mismatch"
    }

    // 2. Verify strictly increasing versionCode against actual installed package.
    val installedInfo = getInstalledPackageInfo(appContext)
    val installedVersionCode = extractLongVersionCode(installedInfo)
    val archiveVersionCode = extractLongVersionCode(archiveInfo)
    if (archiveVersionCode <= installedVersionCode ||
      (minVersionCode != null && archiveVersionCode < minVersionCode)
    ) {
      apkFile.delete()
      return "downgrade_blocked"
    }

    // 3. Verify downloaded APK signing certificate matches installed signing identity
    //    AND expected manifest signing certificate (NEVER uninstall to work around mismatch!).
    val installedCerts = extractSigningCertSha256s(installedInfo)
    val archiveCerts = extractSigningCertSha256s(archiveInfo)
    val normalizedExpected = expectedSigningSha256
      ?.trim()
      ?.lowercase()
      ?.replace(":", "")
      .orEmpty()
    if (installedCerts.isEmpty() ||
      archiveCerts.isEmpty() ||
      archiveCerts != installedCerts ||
      (normalizedExpected.isNotEmpty() && !archiveCerts.contains(normalizedExpected))
    ) {
      apkFile.delete()
      return "signature_mismatch"
    }

    // 4. Verify downloaded APK contains native libraries compatible with this device's ABIs.
    val archiveAbis = extractFlutterAbisFromApk(apkFile.path)
    val deviceAbis = Build.SUPPORTED_ABIS?.toSet() ?: emptySet()
    if (archiveAbis.isNotEmpty() && deviceAbis.isNotEmpty() &&
      archiveAbis.none { it in deviceAbis }
    ) {
      apkFile.delete()
      return "abi_mismatch"
    }

    // 5. Check Android "Install unknown apps" permission; guide user explicitly if denied.
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !pm.canRequestPackageInstalls()) {
      try {
        val permIntent = Intent(
          Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
          Uri.parse("package:$installedPkg")
        ).apply {
          addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        activityContext.startActivity(permIntent)
      } catch (_: Exception) {
        // Still report permission_denied so Flutter surfaces clear guidance.
      }
      return "permission_denied"
    }

    // 6. Launch explicit Android package installer confirmation UI (never silent, never uninstalls).
    val contentUri = FileProvider.getUriForFile(
      appContext,
      "$installedPkg.updater.fileprovider",
      apkFile
    )
    val installIntent = Intent(Intent.ACTION_VIEW).apply {
      setDataAndType(contentUri, "application/vnd.android.package-archive")
      addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
      addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }
    activityContext.startActivity(installIntent)
    return "launched"
  }

  private fun scheduleDailyCheckJob(
    context: Context,
    intervalHours: Long,
    requiresNetwork: Boolean
  ) {
    val scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as? JobScheduler
      ?: return
    val intervalMs = (intervalHours * 60L * 60L * 1000L).coerceAtLeast(15L * 60L * 1000L)
    val component = ComponentName(context, WebsiteUpdateCheckJobService::class.java)
    val builder = JobInfo.Builder(DAILY_CHECK_JOB_ID, component)
      .setPeriodic(intervalMs)
      .setPersisted(true)
      .setRequiredNetworkType(
        if (requiresNetwork) JobInfo.NETWORK_TYPE_ANY else JobInfo.NETWORK_TYPE_NONE
      )
    scheduler.schedule(builder.build())
  }

  private fun cancelDailyCheckJob(context: Context) {
    val scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as? JobScheduler
      ?: return
    scheduler.cancel(DAILY_CHECK_JOB_ID)
  }

  internal fun markBackgroundCheckDue(context: Context) {
    try {
      context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        .edit()
        .putLong(PREF_BACKGROUND_DUE_MS, System.currentTimeMillis())
        .apply()
    } catch (_: Exception) {}
  }
}

/**
 * Lightweight reboot-persisted JobService that marks the 24-hour network-constrained
 * website update check window as due without ever downloading an APK or touching private data.
 */
class WebsiteUpdateCheckJobService : JobService() {
  override fun onStartJob(params: JobParameters?): Boolean {
    WebsiteUpdaterPlugin.markBackgroundCheckDue(applicationContext)
    jobFinished(params, false)
    return false
  }

  override fun onStopJob(params: JobParameters?): Boolean = false
}
