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
import androidx.core.app.RemoteInput
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

/**
 * The Android implementation of zuraffa_notifications: real
 * NotificationCompat posting with channel management, cancellation,
 * pending/delivered introspection, settings launch, the badge count,
 * deeplink passthrough, and tap forwarding back to Dart
 * (`onNotificationTap`).
 *
 * Channel protocol (mirrors the Dart platform interface):
 *  - showNotification → map(id, title, body, subtitle?, category?,
 *    deeplink?, payload?, importance, scheduledAt?, actions?) → posts
 *    immediately (scheduledAt is accepted but deferred to the OS alarm
 *    integration; v1 posts immediately so the permission-gated flow
 *    ships end-to-end). actions, when present, adds notification action
 *    buttons (list of id, title, opensApp, textInput, placeholder?);
 *    textInput actions present the OS quick-reply RemoteInput. v1
 *    degradation: every action opens the app (opensApp=false is
 *    honored on iOS/macOS; the Android background-receiver path is
 *    deferred).
 *  - cancelNotification → id → bool
 *  - cancelAllNotifications → cancels everything this app posted
 *  - getPendingNotifications → active notifications (API 23+)
 *  - getDeliveredNotifications → same surface, delivered view
 *  - openNotificationSettings → the app's notification settings
 *  - registerChannel → NotificationChannel (API 26+), no-op below
 *  - setBadgeCount → int count → null (Android launcher badges are
 *    launcher-dependent; the count is stored and applied as the
 *    notification `number` on the next post)
 *  - tapsReady → null → null (Dart's listenForTaps() is live; flush
 *    the cold-start tap buffered in onAttachedToActivity)
 *  - onNotificationTap (native → Dart) → map(id, actionId, deeplink,
 *    text?) — text carries what the user typed into a text-input
 *    action (null for plain taps)
 */
class ZuraffaNotificationsPlugin :
    FlutterPlugin,
    MethodCallHandler,
    ActivityAware {

    companion object {
        private const val CHANNEL_NAME = "zuraffa_notifications"
        private const val DEFAULT_CHANNEL_ID = "zuraffa_default"
        private const val DEFAULT_NOTIFICATION_ID = 40772

        // Intent extras the content intent carries so a tap can be
        // routed back into Dart with its deeplink.
        private const val EXTRA_NOTIFICATION_ID = "zuraffa_notification_id"
        private const val EXTRA_DEEPLINK = "zuraffa_deeplink"
        private const val EXTRA_ACTION_ID = "zuraffa_action_id"
        // The RemoteInput key a text-input action's typed text rides.
        private const val REMOTE_INPUT_KEY = "zuraffa_text"
        // Importance wire values.
        private const val IMPORTANCE_UNSPECIFIED = "unspecified"
        private const val IMPORTANCE_LOW = "low"
        private const val IMPORTANCE_DEFAULT = "default"
        private const val IMPORTANCE_HIGH = "high"
    }

    private var channel: MethodChannel? = null
    private var applicationContext: Context? = null
    private var activityBinding: ActivityPluginBinding? = null

    // Kept so the exact listener instance can be removed again.
    private val newIntentListener =
        io.flutter.plugin.common.PluginRegistry.NewIntentListener { intent ->
            forwardTap(intent)
        }

    // Tracks every notification id this plugin posted (cancel/pending
    // introspection works off NotificationManager on API 23+; the id
    // set is the fallback below).
    private val postedIds = mutableSetOf<Int>()
    private val idAssignment = mutableMapOf<String, Int>()
    // Distinct PendingIntent request codes per (notification, action)
    // pair — drawn from the same counter as notification ids so they
    // can never collide.
    private val actionRequestCodes = mutableMapOf<String, Int>()
    // Actions per posted notification id — StatusBarNotification extras
    // do not expose them, so they ride this sidecar to make pending()/
    // delivered() round-trip actions the way iOS/macOS do.
    private val activeActions = mutableMapOf<Int, List<Map<String, Any?>>>()
    private var nextNotificationId = DEFAULT_NOTIFICATION_ID

    // The badge count applied to every subsequent notification (Android
    // launcher badges are launcher-dependent; this is the in-app count).
    private var badgeCount = 0

    // Cold-start tap held until Dart is ready: onAttachedToActivity
    // fires during FlutterActivity.onCreate, before the Dart isolate
    // has run listenForTaps(), so an immediate forward would vanish
    // into the handler-less channel. Flushed once on `tapsReady`.
    private var pendingTap: Map<String, Any?>? = null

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
            "setBadgeCount" -> {
                badgeCount = (call.arguments as? Int) ?: 0
                result.success(null)
            }
            "tapsReady" -> {
                flushPendingTap()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    // ------------------------------------------------------------------
    // activity lifecycle (tap forwarding)
    // ------------------------------------------------------------------

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        binding.addOnNewIntentListener(newIntentListener)
        // Cold start: hold the launcher intent until Dart's
        // listenForTaps() invokes `tapsReady`, then flush the
        // buffered tap once.
        pendingTap = extractTap(binding.activity.intent)
    }

    override fun onDetachedFromActivity() {
        activityBinding?.removeOnNewIntentListener(newIntentListener)
        activityBinding = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        onAttachedToActivity(binding)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        onDetachedFromActivity()
    }

    /** Sends a tapped notification (intent extras) back to Dart. */
    private fun forwardTap(intent: Intent?): Boolean {
        val tap = extractTap(intent) ?: return false
        channel?.invokeMethod("onNotificationTap", tap)
        return true
    }

    /** The tap map an intent carries, or null when it carries none. */
    private fun extractTap(intent: Intent?): Map<String, Any?>? {
        val id = intent?.getStringExtra(EXTRA_NOTIFICATION_ID) ?: return null
        val remoteResults = RemoteInput.getResultsFromIntent(intent)
        return mapOf(
            "id" to id,
            "actionId" to (
                intent.getStringExtra(EXTRA_ACTION_ID) ?: "default"
                ),
            "deeplink" to intent.getStringExtra(EXTRA_DEEPLINK),
            "text" to remoteResults?.getCharSequence(REMOTE_INPUT_KEY)?.toString(),
        )
    }

    /** Delivers the buffered cold-start tap now that Dart listens. */
    private fun flushPendingTap() {
        pendingTap?.let { tap ->
            channel?.invokeMethod("onNotificationTap", tap)
        }
        pendingTap = null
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
        val deeplink = map["deeplink"]?.toString()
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
            .setNumber(badgeCount)

        if (subtitle != null) {
            builder.setSubText(subtitle)
        }
        if (category != null) {
            builder.setCategory(category)
        }

        // Content intent: opens the app's launcher activity carrying
        // the notification id + deeplink so a tap routes back to Dart.
        val launchIntent = context.packageManager
            .getLaunchIntentForPackage(context.packageName)
        if (launchIntent != null) {
            launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            launchIntent.putExtra(EXTRA_NOTIFICATION_ID, id)
            if (deeplink != null) {
                launchIntent.putExtra(EXTRA_DEEPLINK, deeplink)
            }
            launchIntent.putExtra(EXTRA_ACTION_ID, "default")
            val contentIntent = PendingIntent.getActivity(
                context,
                notificationId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            builder.setContentIntent(contentIntent)
        }

        // Action buttons: each opens the launcher activity carrying its
        // action id (v1 degradation: opensApp=false still opens the app;
        // the background-receiver path is deferred). textInput actions
        // add the OS quick-reply RemoteInput whose typed text rides the
        // tap back to Dart.
        @Suppress("UNCHECKED_CAST")
        val actions = (map["actions"] as? List<Map<String, Any?>>)
            ?: emptyList()
        for (action in actions) {
            val actionId = "${action["id"] ?: continue}"
            val actionTitle = "${action["title"] ?: actionId}"
            val actionIntent = context.packageManager
                .getLaunchIntentForPackage(context.packageName) ?: continue
            actionIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            actionIntent.putExtra(EXTRA_NOTIFICATION_ID, id)
            if (deeplink != null) {
                actionIntent.putExtra(EXTRA_DEEPLINK, deeplink)
            }
            actionIntent.putExtra(EXTRA_ACTION_ID, actionId)
            val actionPendingIntent = PendingIntent.getActivity(
                context,
                actionRequestCodeFor(id, actionId),
                actionIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val actionBuilder = NotificationCompat.Action.Builder(
                android.R.drawable.ic_dialog_info,
                actionTitle,
                actionPendingIntent,
            )
            if (action["textInput"] == true) {
                actionBuilder.addRemoteInput(
                    RemoteInput.Builder(REMOTE_INPUT_KEY)
                        .setLabel(action["placeholder"]?.toString() ?: actionTitle)
                        .build()
                )
            }
            builder.addAction(actionBuilder.build())
        }
        if (actions.isNotEmpty()) {
            activeActions[notificationId] = actions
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
        actionRequestCodes.keys.removeAll { it.startsWith("$id|") }
        activeActions.remove(notificationId)
        NotificationManagerCompat.from(context).cancel(notificationId)
        postedIds.remove(notificationId)
        return true
    }

    private fun cancelAll() {
        val context = applicationContext ?: return
        NotificationManagerCompat.from(context).cancelAll()
        postedIds.clear()
        idAssignment.clear()
        actionRequestCodes.clear()
        activeActions.clear()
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
                "actions" to activeActions[statusBar.id],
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

    /** Unique PendingIntent request code per (notification, action). */
    private fun actionRequestCodeFor(id: String, actionId: String): Int {
        val key = "$id|$actionId"
        return actionRequestCodes.getOrPut(key) { nextNotificationId++ }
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
