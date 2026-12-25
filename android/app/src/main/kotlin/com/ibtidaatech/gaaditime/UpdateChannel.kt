package com.ibtidaatech.gaaditime

import android.app.Activity
import android.os.Build
import com.google.android.play.core.appupdate.AppUpdateInfo
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.appupdate.AppUpdateOptions
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Asks Google Play about updates and opens its full-screen update page. */
object UpdateChannel {
    private val options = AppUpdateOptions.newBuilder(AppUpdateType.IMMEDIATE).build()

    fun register(activity: Activity, messenger: BinaryMessenger) {
        MethodChannel(messenger, "com.ibtidaatech.gaaditime/update").setMethodCallHandler { call, result ->
            when (call.method) {
                "check" -> check(activity, result)
                "start" -> start(activity, result)
                else -> result.notImplemented()
            }
        }
    }

    private fun started(info: AppUpdateInfo) =
        info.updateAvailability() == UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS

    private fun check(activity: Activity, result: MethodChannel.Result) {
        AppUpdateManagerFactory.create(activity).appUpdateInfo
            .addOnSuccessListener { info ->
                result.success(
                    mapOf(
                        "available" to
                            (started(info) || info.updateAvailability() == UpdateAvailability.UPDATE_AVAILABLE),
                        "started" to started(info),
                        "installed" to installed(activity),
                    ),
                )
            }
            .addOnFailureListener { result.error("check", it.message, null) }
    }

    private fun start(activity: Activity, result: MethodChannel.Result) {
        val manager = AppUpdateManagerFactory.create(activity)
        manager.appUpdateInfo
            .addOnSuccessListener { info ->
                if (!started(info) && !info.isUpdateTypeAllowed(options)) {
                    result.success("blocked")
                } else {
                    manager.startUpdateFlow(info, activity, options)
                        .addOnSuccessListener { code ->
                            result.success(
                                when (code) {
                                    Activity.RESULT_OK -> "ok"
                                    Activity.RESULT_CANCELED -> "cancelled"
                                    else -> "failed"
                                },
                            )
                        }
                        .addOnFailureListener { result.success("failed") }
                }
            }
            .addOnFailureListener { result.success("failed") }
    }

    @Suppress("DEPRECATION")
    private fun installed(activity: Activity): Int {
        val info = activity.packageManager.getPackageInfo(activity.packageName, 0)
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode.toInt()
        } else {
            info.versionCode
        }
    }
}
