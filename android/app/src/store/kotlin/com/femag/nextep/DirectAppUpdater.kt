package com.femag.nextep

import android.app.Activity
import android.os.Build
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Store-compliant stub compiled into the `store` flavor (Google Play, Galaxy Store,
 * Uptodown, Huawei AppGallery, Amazon). Contains zero APK install intents or permissions.
 */
object DirectAppUpdater {
    private const val CHANNEL = "com.femag.nextep/app_updater"

    fun register(activity: Activity, flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getCapabilities" -> {
                        result.success(
                            mapOf(
                                "supported" to false,
                                "channel" to BuildConfig.DISTRIBUTION_CHANNEL,
                                "canRequestPackageInstalls" to false,
                                "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
                            ),
                        )
                    }

                    "openUnknownSourcesSettings" -> result.success(false)
                    "installApk" -> result.success("unsupported")
                    else -> result.notImplemented()
                }
            }
    }
}
