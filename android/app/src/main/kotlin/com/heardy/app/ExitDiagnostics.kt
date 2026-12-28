package com.heardy.app

import android.app.Activity
import android.app.ActivityManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings

/** Motivos de los últimos cierres que guarda Android. Solo se leen; nada sale del dispositivo. */
object ExitDiagnostics {
    private const val MAX_RECORDS = 5

    fun read(context: Context): Map<String, Any> {
        val device = "${Build.MANUFACTURER} ${Build.MODEL}, Android ${Build.VERSION.RELEASE}"
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            return mapOf("supported" to false, "device" to device, "exits" to emptyList<Any>())
        }
        val manager = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val exits = manager.getHistoricalProcessExitReasons(context.packageName, 0, MAX_RECORDS).map {
            mapOf(
                "reason" to it.reason,
                "importance" to it.importance,
                "timestamp" to it.timestamp,
                "status" to it.status,
                "description" to (it.description ?: ""),
            )
        }
        return mapOf("supported" to true, "device" to device, "exits" to exits)
    }

    /** Lista de optimización de batería; si el fabricante la quitó, la ficha de la app. */
    fun openBatterySettings(activity: Activity): Boolean {
        val candidates = listOf(
            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", activity.packageName, null)),
        )
        for (intent in candidates) {
            try {
                activity.startActivity(intent)
                return true
            } catch (e: ActivityNotFoundException) {
                continue
            } catch (e: SecurityException) {
                continue
            }
        }
        return false
    }
}
