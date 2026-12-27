package com.yourname.deardiary

import android.app.Activity
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ClipData
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.zip.ZipFile

/**
 * Native Android channel backing Dear Diary's website-channel updater.
 *
 * Security & data-preservation guarantees:
 * - Reads actual installed versionCode, package ID, signing certificate SHA-256,
 *   installed APK ABI, device supported ABIs, and SDK level directly from Android.
 * - Verifies downloaded APK package ID, strictly increasing versionCode, matching
 *   signing certificate(s), and compatible ABI on a background thread BEFORE
 *   opening Android's explicit package installer confirmation UI.
 * - Uses scoped UpdaterFileProvider + ClipData + explicit URI permission grants
 *   targeting the system PackageInstaller with ACTION_INSTALL_PACKAGE & ACTION_VIEW
 *   fallbacks for stock Android, OneUI, MIUI/HyperOS, and other OEM ROMs.
 * - NEVER triggers uninstall, NEVER clears app data, and NEVER installs silently.
 */
object WebsiteUpdaterPlugin {
  const val CHANNEL_NAME = "com.yourname.deardiary/website_updater"
  private const val DAILY_CHECK_JOB_ID = 70101
  private const val PREFS_NAME = "FlutterSharedPreferences"
  private const val PREF_BACKGROUND_DUE_MS = "flutter.dear_diary.updater.bg_due_ms.v1"
  private const val APK_MIME_TYPE = "application/vnd.android.package-archive"

  private val SYSTEM_INSTALLER_PACKAGES = listOf(
    "com.google.android.packageinstaller",
    "com.android.packageinstaller",
    "com.miui.packageinstaller",
    "com.samsung.android.packageinstaller",
    "com.oplus.appdetail",
    "com.coloros.appdetail",
    "com.vivo.appinstaller",
    "com.huawei.appmarket"
  )

  private val ioExecutor = Executors.newSingleThreadExecutor()
  private val mainHandler = Handler(Looper.getMainLooper())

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
          ioExecutor.execute {
            try {
              val info = buildInstalledAppInfo(appContext)
              mainHandler.post { result.success(info) }
            } catch (e: Exception) {
              mainHandler.post {
                result.error("UPDATER_ERROR", e.message ?: "Failed to read installed app info", null)
              }
            }
          }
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

          // Perform 100–200 MB APK signature/archive/ABI verification off the UI thread
          // so tapping "Ready to install" never freezes the UI or risks ANR.
          ioExecutor.execute {
            val verification = try {
              verifyApkBeforeInstall(
                appContext = appContext,
                filePath = filePath,
                expectedPackageId = expectedPkg,
                expectedSigningSha256 = expectedCert,
                minVersionCode = minVersionCodeNum?.toLong()
              )
            } catch (e: Exception) {
              ApkVerificationResult.Failed("launch_failed:${e.message ?: "APK verification error"}")
            }

            mainHandler.post {
              when (verification) {
                is ApkVerificationResult.Failed -> result.success(verification.code)
                is ApkVerificationResult.Verified -> {
                  val launchOutcome = openAndroidInstaller(
                    appContext = appContext,
                    activityContext = activityContext,
                    apkFile = verification.apkFile
                  )
                  result.success(launchOutcome)
                }
              }
            }
          }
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

  private sealed class ApkVerificationResult {
    data class Verified(val apkFile: File) : ApkVerificationResult()
    data class Failed(val code: String) : ApkVerificationResult()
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
    val primary = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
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
    if (extractSigningCertSha256s(primary).isNotEmpty()) {
      return primary
    }
    @Suppress("DEPRECATION")
    return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
      pm.getPackageInfo(
        context.packageName,
        PackageManager.PackageInfoFlags.of(PackageManager.GET_SIGNATURES.toLong())
      )
    } else {
      pm.getPackageInfo(context.packageName, PackageManager.GET_SIGNATURES)
    }
  }

  /**
   * Parses an uninstalled APK archive across Android 8–15 and OEM ROM quirks.
   *
   * On several Android 9–15 builds, `getPackageArchiveInfo` with
   * `GET_SIGNING_CERTIFICATES` alone can return `null` OR empty `signingInfo`,
   * whereas `GET_SIGNATURES` (or combined flags) reliably populates the signer
   * certificate list. Try all supported flag combinations before declaring failure.
   */
  private fun getArchivePackageInfo(pm: PackageManager, apkPath: String): PackageInfo? {
    fun query(flags: Long): PackageInfo? {
      return try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
          pm.getPackageArchiveInfo(apkPath, PackageManager.PackageInfoFlags.of(flags))
        } else {
          @Suppress("DEPRECATION")
          pm.getPackageArchiveInfo(apkPath, flags.toInt())
        }
      } catch (_: Exception) {
        null
      }
    }

    @Suppress("DEPRECATION")
    val flagAttempts = mutableListOf<Long>()
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
      flagAttempts.add(PackageManager.GET_SIGNING_CERTIFICATES.toLong())
      @Suppress("DEPRECATION")
      flagAttempts.add(
        PackageManager.GET_SIGNING_CERTIFICATES.toLong() or PackageManager.GET_SIGNATURES.toLong()
      )
    }
    @Suppress("DEPRECATION")
    flagAttempts.add(PackageManager.GET_SIGNATURES.toLong())

    var bestMetadataOnly: PackageInfo? = null
    for (flags in flagAttempts) {
      val candidate = query(flags)
      if (candidate != null) {
        if (extractSigningCertSha256s(candidate).isNotEmpty()) {
          return candidate
        }
        if (bestMetadataOnly == null) {
          bestMetadataOnly = candidate
        }
      }
    }
    return bestMetadataOnly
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

  private fun verifyApkBeforeInstall(
    appContext: Context,
    filePath: String?,
    expectedPackageId: String?,
    expectedSigningSha256: String?,
    minVersionCode: Long?
  ): ApkVerificationResult {
    if (filePath.isNullOrBlank()) return ApkVerificationResult.Failed("invalid_apk")

    val updatesDir = getUpdatesDir(appContext).canonicalFile
    val apkFile = File(filePath).canonicalFile
    val updatesPrefix = updatesDir.path + File.separator
    if (!apkFile.exists() || !apkFile.isFile || !apkFile.path.startsWith(updatesPrefix)) {
      return ApkVerificationResult.Failed("invalid_apk")
    }

    val pm = appContext.packageManager
    val archiveInfo = getArchivePackageInfo(pm, apkFile.path)
    if (archiveInfo == null) {
      apkFile.delete()
      return ApkVerificationResult.Failed("invalid_apk")
    }

    // 1. Verify exact package ID matches this installed app (in-place upgrade only).
    val installedPkg = appContext.packageName
    if (archiveInfo.packageName != installedPkg ||
      (!expectedPackageId.isNullOrBlank() && archiveInfo.packageName != expectedPackageId.trim())
    ) {
      apkFile.delete()
      return ApkVerificationResult.Failed("package_mismatch")
    }

    // 2. Verify strictly increasing versionCode against actual installed package.
    val installedInfo = getInstalledPackageInfo(appContext)
    val installedVersionCode = extractLongVersionCode(installedInfo)
    val archiveVersionCode = extractLongVersionCode(archiveInfo)
    if (archiveVersionCode <= installedVersionCode ||
      (minVersionCode != null && archiveVersionCode < minVersionCode)
    ) {
      apkFile.delete()
      return ApkVerificationResult.Failed("downgrade_blocked")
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
      return ApkVerificationResult.Failed("signature_mismatch")
    }

    // 4. Verify downloaded APK contains native libraries compatible with this device's ABIs.
    val archiveAbis = extractFlutterAbisFromApk(apkFile.path)
    val deviceAbis = Build.SUPPORTED_ABIS?.toSet() ?: emptySet()
    if (archiveAbis.isNotEmpty() && deviceAbis.isNotEmpty() &&
      archiveAbis.none { it in deviceAbis }
    ) {
      apkFile.delete()
      return ApkVerificationResult.Failed("abi_mismatch")
    }

    return ApkVerificationResult.Verified(apkFile)
  }

  private fun queryHandlers(pm: PackageManager, intent: Intent): List<ResolveInfo> {
    return try {
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        pm.queryIntentActivities(
          intent,
          PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DEFAULT_ONLY.toLong())
        )
      } else {
        @Suppress("DEPRECATION")
        pm.queryIntentActivities(intent, PackageManager.MATCH_DEFAULT_ONLY)
      }
    } catch (_: Exception) {
      emptyList()
    }
  }

  private fun pickPreferredInstallerPackage(handlers: List<ResolveInfo>): String? {
    if (handlers.isEmpty()) return null
    val byPackage = handlers.mapNotNull { it.activityInfo?.packageName }.toSet()
    for (known in SYSTEM_INSTALLER_PACKAGES) {
      if (known in byPackage) return known
    }
    // Prefer any system-installed handler over a 3rd-party file manager
    for (info in handlers) {
      val appInfo = info.activityInfo?.applicationInfo ?: continue
      val isSystem = (appInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0 ||
        (appInfo.flags and ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) != 0
      if (isSystem) {
        return info.activityInfo.packageName
      }
    }
    return null
  }

  private fun openAndroidInstaller(
    appContext: Context,
    activityContext: Context,
    apkFile: File
  ): String {
    val installedPkg = appContext.packageName
    val pm = appContext.packageManager
    val launchContext: Context = if (activityContext is Activity && !activityContext.isFinishing) {
      activityContext
    } else {
      appContext
    }
    val needsNewTask = launchContext !is Activity

    // 1. Check Android "Install unknown apps" permission; guide user explicitly if denied.
    //    Keep the verified APK intact on disk so returning and tapping Install works immediately.
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !pm.canRequestPackageInstalls()) {
      tryOpenUnknownSourcesSettings(launchContext, installedPkg)
      return "permission_denied"
    }

    // 2. Build scoped FileProvider content URI (cacheDir/updates/ only).
    val contentUri = try {
      FileProvider.getUriForFile(
        appContext,
        "$installedPkg.updater.fileprovider",
        apkFile
      )
    } catch (e: Exception) {
      return "launch_failed:FileProvider URI error (${e.message ?: "unknown"})"
    }

    // 3. Build explicit Android PackageInstaller intents with ClipData + URI read grants.
    //    Try system PackageInstaller via ACTION_VIEW first, then ACTION_INSTALL_PACKAGE
    //    (which MIUI/HyperOS/OEM installers often prefer), then generic ACTION_VIEW.
    val viewIntent = Intent(Intent.ACTION_VIEW).apply {
      setDataAndType(contentUri, APK_MIME_TYPE)
      addCategory(Intent.CATEGORY_DEFAULT)
      clipData = ClipData.newRawUri("Dear Diary Update", contentUri)
      addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
      if (needsNewTask) {
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      }
    }

    @Suppress("DEPRECATION")
    val installPkgIntent = Intent(Intent.ACTION_INSTALL_PACKAGE).apply {
      data = contentUri
      clipData = ClipData.newRawUri("Dear Diary Update", contentUri)
      addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
      putExtra(Intent.EXTRA_NOT_UNKNOWN_SOURCE, true)
      putExtra(Intent.EXTRA_INSTALLER_PACKAGE_NAME, installedPkg)
      if (needsNewTask) {
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      }
    }

    val viewHandlers = queryHandlers(pm, viewIntent)
    val installHandlers = queryHandlers(pm, installPkgIntent)
    val allHandlerPackages = (viewHandlers + installHandlers)
      .mapNotNull { it.activityInfo?.packageName }
      .toSet()
    for (pkg in allHandlerPackages) {
      try {
        appContext.grantUriPermission(pkg, contentUri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
      } catch (_: Exception) {}
    }

    val preferredSystemPkg = pickPreferredInstallerPackage(installHandlers)
      ?: pickPreferredInstallerPackage(viewHandlers)

    val attempts = mutableListOf<Intent>()
    if (preferredSystemPkg != null) {
      attempts.add(Intent(installPkgIntent).setPackage(preferredSystemPkg))
      attempts.add(Intent(viewIntent).setPackage(preferredSystemPkg))
    }
    attempts.add(installPkgIntent)
    attempts.add(viewIntent)
    attempts.add(Intent(viewIntent).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))

    var lastError: String? = null
    for (intent in attempts) {
      try {
        launchContext.startActivity(intent)
        return "launched"
      } catch (e: Exception) {
        lastError = "${e.javaClass.simpleName}: ${e.message ?: "failed"}"
      }
    }

    return "launch_failed:${lastError ?: "No Android package installer activity available"}"
  }

  private fun tryOpenUnknownSourcesSettings(launchContext: Context, installedPkg: String): Boolean {
    val needsNewTask = launchContext !is Activity
    val specificIntent = Intent(
      Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
      Uri.parse("package:$installedPkg")
    ).apply {
      if (needsNewTask) addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }
    try {
      launchContext.startActivity(specificIntent)
      return true
    } catch (_: Exception) {}

    val fallbackIntent = Intent(Settings.ACTION_SECURITY_SETTINGS).apply {
      addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }
    return try {
      launchContext.startActivity(fallbackIntent)
      true
    } catch (_: Exception) {
      false
    }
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
