package com.zuraffa.notifications

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

/**
 * The Android implementation of zuraffa_notifications: real
 * NotificationCompat posting with channel management, cancellation,
 * pending/delivered introspection, and settings launch.
 *
 * Channel protocol (mirrors the Dart platform interface):
 *  - showNotification → map(id, title, body, subtitle?, category?,
 *    importance, scheduledAt?) → posts immediately (scheduledAt is
 *    accepted but deferred to the OS alarm integration; v1 posts
 *    immediately so the permission-gated flow ships end-to-end)
 *  - cancelNotification → id → bool
 *  - cancelAllNotifications → cancels everything this app posted
 *  - getPendingNotifications → active notifications (API 23+)
 *  - getDeliveredNotifications → same surface, delivered view
 *  - openNotificationSettings → the app's notification settings
 *  - registerChannel → NotificationChannel (API 26+), no-op below
 */
class ZuraffaNotificationsPlugin :
    FlutterPlugin,
    MethodCallHandler {

    companion object {
        private const val CHANNEL_NAME = "zuraffa_notifications"
        private const val DEFAULT_CHANNEL_ID = "zuraffa_default"
        private const val DEFAULT_NOTIFICATION_ID = 40772

        // Importance wire values.
        private const val IMPORTANCE_UNSPECIFIED = "unspecified"
        private const val IMPORTANCE_LOW = "low"
        private const val IMPORTANCE_DEFAULT = "default"
        private const val IMPORTANCE_HIGH = "high"
    }

    private var channel: MethodChannel? = null
    private var applicationContext: Context? = null

    // Tracks every notification id this plugin posted (cancel/pending
    // introspection works off NotificationManager on API 23+; the id
    // set is the fallback below).
    private val postedIds = mutableSetOf<Int>()
    private val idAssignment = mutableMapOf<String, Int>()
    private var nextNotificationId = DEFAULT_NOTIFICATION_ID

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        applicationContext = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME).also {
            it.setMethodCallHandler(this)
        }
        ensureDefaultChannel()
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        applicationContext = null
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "showNotification" -> {
                @Suppress("UNCHECKED_CAST")
                val notification = call.arguments as? Map<String, Any?>
                    ?: emptyMap<String, Any?>()
                showNotification(notification, result)
            }
            "cancelNotification" -> {
                val id = call.arguments as? String ?: ""
                result.success(cancelNotification(id))
            }
            "cancelAllNotifications" -> {
                cancelAll()
                result.success(null)
            }
            "getPendingNotifications" ->
                result.success(activeNotificationsSnapshot())
            "getDeliveredNotifications" ->
                result.success(activeNotificationsSnapshot())
            "openNotificationSettings" ->
                result.success(openNotificationSettings())
            "registerChannel" -> {
                @Suppress("UNCHECKED_CAST")
                val channelMap = call.arguments as? Map<String, Any?>
                    ?: emptyMap<String, Any?>()
                registerChannel(channelMap)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    // ------------------------------------------------------------------
    // show
    // ------------------------------------------------------------------

    private fun showNotification(map: Map<String, Any?>, result: Result) {
        val context = applicationContext
        if (context == null) {
            result.error("no_context", "Application context unavailable", null)
            return
        }

        val id = "${map["id"] ?: ""}"
        val title = "${map["title"] ?: ""}"
        val body = "${map["body"] ?: ""}"
        val subtitle = map["subtitle"]?.toString()
        val category = map["category"]?.toString()
        val importanceWire = "${map["importance"] ?: IMPORTANCE_DEFAULT}"
        val channelId = category ?: DEFAULT_CHANNEL_ID

        ensureChannel(channelId, "Zuraffa", importanceWire)

        val notificationId = notificationIdFor(id)
        val builder = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setPriority(priorityFor(importanceWire))

        if (subtitle != null) {
            builder.setSubText(subtitle)
        }
        if (category != null) {
            builder.setCategory(category)
        }

        // Content intent: opens the app's launcher activity.
        val launchIntent = context.packageManager
            .getLaunchIntentForPackage(context.packageName)
        if (launchIntent != null) {
            launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            val contentIntent = PendingIntent.getActivity(
                context,
                notificationId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            builder.setContentIntent(contentIntent)
        }

        try {
            NotificationManagerCompat.from(context).notify(notificationId, builder.build())
            postedIds.add(notificationId)
            result.success(null)
        } catch (security: SecurityException) {
            // POST_NOTIFICATIONS not granted on API 33+.
            result.error(
                "notification_permission",
                "Notification permission not granted",
                security.message,
            )
        }
    }

    // ------------------------------------------------------------------
    // cancel
    // ------------------------------------------------------------------

    private fun cancelNotification(id: String): Boolean {
        val context = applicationContext ?: return false
        val notificationId = idAssignment.remove(id) ?: return false
        NotificationManagerCompat.from(context).cancel(notificationId)
        postedIds.remove(notificationId)
        return true
    }

    private fun cancelAll() {
        val context = applicationContext ?: return
        NotificationManagerCompat.from(context).cancelAll()
        postedIds.clear()
        idAssignment.clear()
    }

    // ------------------------------------------------------------------
    // introspection
    // ------------------------------------------------------------------

    /** Active notifications as channel-map snapshots (API 23+). */
    private fun activeNotificationsSnapshot(): List<Map<String, Any?>> {
        val context = applicationContext ?: return emptyList()
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as? NotificationManager ?: return emptyList()

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            return emptyList()
        }

        return manager.activeNotifications.mapNotNull { statusBar ->
            val extras = statusBar.notification?.extras ?: return@mapNotNull null
            mapOf(
                "id" to reverseIdLookup(statusBar.id),
                "title" to (extras.getCharSequence(
                    android.app.Notification.EXTRA_TITLE,
                )?.toString() ?: ""),
                "body" to (extras.getCharSequence(
                    android.app.Notification.EXTRA_TEXT,
                )?.toString() ?: ""),
                "importance" to IMPORTANCE_DEFAULT,
            )
        }
    }

    // ------------------------------------------------------------------
    // channels
    // ------------------------------------------------------------------

    private fun ensureDefaultChannel() {
        ensureChannel(DEFAULT_CHANNEL_ID, "Zuraffa", IMPORTANCE_DEFAULT)
    }

    private fun registerChannel(map: Map<String, Any?>) {
        val id = "${map["id"] ?: return}"
        val name = "${map["name"] ?: id}"
        val importance = "${map["importance"] ?: IMPORTANCE_DEFAULT}"
        ensureChannel(id, name, importance)
    }

    private fun ensureChannel(id: String, name: String, importanceWire: String) {
        val context = applicationContext ?: return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as? NotificationManager ?: return
        if (manager.getNotificationChannel(id) != null) return

        val channel = NotificationChannel(
            id,
            name,
            managerImportanceFor(importanceWire),
        )
        manager.createNotificationChannel(channel)
    }

    // ------------------------------------------------------------------
    // settings
    // ------------------------------------------------------------------

    private fun openNotificationSettings(): Boolean {
        val context = applicationContext ?: return false
        return try {
            val intent = Intent(
                android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS,
            ).putExtra(
                android.provider.Settings.EXTRA_APP_PACKAGE,
                context.packageName,
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    // ------------------------------------------------------------------
    // helpers
    // ------------------------------------------------------------------

    private fun notificationIdFor(id: String): Int {
        val existing = idAssignment[id]
        if (existing != null) return existing
        val assigned = nextNotificationId++
        idAssignment[id] = assigned
        return assigned
    }

    private fun reverseIdLookup(notificationId: Int): String {
        return idAssignment.entries
            .firstOrNull { it.value == notificationId }
            ?.key ?: notificationId.toString()
    }

    private fun priorityFor(wire: String): Int = when (wire) {
        IMPORTANCE_HIGH -> NotificationCompat.PRIORITY_HIGH
        IMPORTANCE_LOW -> NotificationCompat.PRIORITY_LOW
        IMPORTANCE_UNSPECIFIED -> NotificationCompat.PRIORITY_DEFAULT
        else -> NotificationCompat.PRIORITY_DEFAULT
    }

    private fun managerImportanceFor(wire: String): Int = when (wire) {
        IMPORTANCE_HIGH -> NotificationManager.IMPORTANCE_HIGH
        IMPORTANCE_LOW -> NotificationManager.IMPORTANCE_LOW
        IMPORTANCE_UNSPECIFIED -> NotificationManager.IMPORTANCE_UNSPECIFIED
        else -> NotificationManager.IMPORTANCE_DEFAULT
    }
}
