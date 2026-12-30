package com.femag.nextep

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Native bridge compiled ONLY into the `direct` flavor (GitHub Releases / website APK).
 * Launches Android's system PackageInstaller sheet for a verified downloaded APK.
 */
object DirectAppUpdater {
    private const val CHANNEL = "com.femag.nextep/app_updater"

    fun register(activity: Activity, flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getCapabilities" -> {
                        val canInstall = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            activity.packageManager.canRequestPackageInstalls()
                        } else {
                            true
                        }
                        result.success(
                            mapOf(
                                "supported" to true,
                                "channel" to BuildConfig.DISTRIBUTION_CHANNEL,
                                "canRequestPackageInstalls" to canInstall,
                                "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
                            ),
                        )
                    }

                    "openUnknownSourcesSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:${activity.packageName}"),
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            activity.startActivity(intent)
                        }
                        result.success(true)
                    }

                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_PATH", "APK path is empty.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val apkFile = File(path).canonicalFile
                            val allowedDir = File(activity.cacheDir, "updates").canonicalFile
                            if (!apkFile.exists() || !apkFile.path.startsWith(allowedDir.path)) {
                                result.error(
                                    "INVALID_FILE",
                                    "APK must exist inside app cache/updates.",
                                    null,
                                )
                                return@setMethodCallHandler
                            }

                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                                !activity.packageManager.canRequestPackageInstalls()
                            ) {
                                result.success("needs_permission")
                                return@setMethodCallHandler
                            }

                            val contentUri = FileProvider.getUriForFile(
                                activity,
                                "${activity.packageName}.update_provider",
                                apkFile,
                            )
                            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(
                                    contentUri,
                                    "application/vnd.android.package-archive",
                                )
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            activity.startActivity(installIntent)
                            result.success("launched")
                        } catch (e: Exception) {
                            result.error("INSTALL_ERROR", e.message, null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
