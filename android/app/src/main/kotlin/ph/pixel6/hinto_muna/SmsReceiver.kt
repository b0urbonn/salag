package ph.pixel6.hinto_muna

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.role.RoleManager
import android.content.BroadcastReceiver
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.ContactsContract
import android.provider.Telephony
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat

/**
 * Real-time offline incoming SMS listener supporting BOTH:
 * 1) Full Default SMS App delivery (`SMS_DELIVER`, writes to Android Telephony Inbox)
 * 2) Side-by-side live SMS monitoring (`SMS_RECEIVED`) when another app is default.
 */
class SmsReceiver : BroadcastReceiver() {
    companion object {
        const val CHANNEL_SCAM_ALERTS = "hinto_muna_scam_alerts"
        const val CHANNEL_MESSAGES = "hinto_muna_messages"
        const val EXTRA_ALERT_SMS_BODY = "hinto_muna_alert_sms_body"
        const val EXTRA_ALERT_SMS_SENDER = "hinto_muna_alert_sms_sender"
        const val PREFS_NAME = "hinto_muna_native_prefs"
        const val KEY_AUTO_ALERT = "auto_alert_enabled"

        @Volatile
        private var lastFingerprint: String = ""
        @Volatile
        private var lastFingerprintTime: Long = 0L

        fun ensureNotificationChannels(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

            val alertChannel = NotificationChannel(
                CHANNEL_SCAM_ALERTS,
                "Scam SMS Alerts",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Instant offline warnings when an incoming SMS matches PH scam red flags."
                enableVibration(true)
            }

            val messageChannel = NotificationChannel(
                CHANNEL_MESSAGES,
                "SMS Messages",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = "Incoming SMS notifications when Hinto Muna is set as your default SMS app."
            }

            manager.createNotificationChannel(alertChannel)
            manager.createNotificationChannel(messageChannel)
        }

        /**
         * Resolves a local contact display name strictly offline via Android's
         * ContactsContract PhoneLookup when READ_CONTACTS is granted.
         */
        fun resolveContactName(context: Context, rawAddress: String): String? {
            val trimmed = rawAddress.trim()
            if (trimmed.isEmpty() || !trimmed.any { it.isDigit() }) return null
            if (ContextCompat.checkSelfPermission(
                    context,
                    Manifest.permission.READ_CONTACTS
                ) != PackageManager.PERMISSION_GRANTED
            ) {
                return null
            }
            return try {
                val uri = Uri.withAppendedPath(
                    ContactsContract.PhoneLookup.CONTENT_FILTER_URI,
                    Uri.encode(trimmed)
                )
                context.contentResolver.query(
                    uri,
                    arrayOf(ContactsContract.PhoneLookup.DISPLAY_NAME),
                    null,
                    null,
                    null
                )?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val idx = cursor.getColumnIndex(ContactsContract.PhoneLookup.DISPLAY_NAME)
                        if (idx >= 0) {
                            cursor.getString(idx)?.trim()?.ifEmpty { null }
                        } else {
                            null
                        }
                    } else {
                        null
                    }
                }
            } catch (_: Exception) {
                null
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action != Telephony.Sms.Intents.SMS_DELIVER_ACTION &&
            action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION
        ) {
            return
        }

        val isDefaultSms = isDefaultSmsApp(context)
        // When Hinto Muna IS the default SMS app, Android delivers BOTH SMS_DELIVER
        // and SMS_RECEIVED. Process strictly SMS_DELIVER to avoid duplicate inserts/alerts.
        if (isDefaultSms && action == Telephony.Sms.Intents.SMS_RECEIVED_ACTION) {
            return
        }
        if (!isDefaultSms && action == Telephony.Sms.Intents.SMS_DELIVER_ACTION) {
            return
        }

        val messages = Telephony.Sms.Intents.getMessagesFromIntent(intent)
        if (messages.isNullOrEmpty()) return

        // Reassemble multi-part SMS segments by sender
        val grouped = linkedMapOf<String, StringBuilder>()
        var timestamp = System.currentTimeMillis()
        for (sms in messages) {
            val sender = sms.displayOriginatingAddress ?: sms.originatingAddress ?: "Unknown"
            val body = sms.displayMessageBody ?: sms.messageBody ?: ""
            grouped.getOrPut(sender) { StringBuilder() }.append(body)
            if (sms.timestampMillis > 0L) {
                timestamp = sms.timestampMillis
            }
        }

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val autoAlertEnabled = prefs.getBoolean(KEY_AUTO_ALERT, true)

        for ((sender, bodyBuilder) in grouped) {
            val body = bodyBuilder.toString().trim()
            if (body.isEmpty()) continue

            // Short dedupe window in case OEM broadcasts twice
            val fp = "$sender|${body.hashCode()}"
            val now = System.currentTimeMillis()
            if (fp == lastFingerprint && (now - lastFingerprintTime) < 3000L) {
                continue
            }
            lastFingerprint = fp
            lastFingerprintTime = now

            // 1. If we are Default SMS App, persist into Android Telephony Inbox
            if (isDefaultSms && action == Telephony.Sms.Intents.SMS_DELIVER_ACTION) {
                try {
                    val values = ContentValues().apply {
                        put(Telephony.Sms.ADDRESS, sender)
                        put(Telephony.Sms.BODY, body)
                        put(Telephony.Sms.DATE, timestamp)
                        put(Telephony.Sms.READ, 0)
                        put(Telephony.Sms.SEEN, 0)
                        put(Telephony.Sms.TYPE, Telephony.Sms.MESSAGE_TYPE_INBOX)
                    }
                    context.contentResolver.insert(Telephony.Sms.Inbox.CONTENT_URI, values)
                } catch (_: Exception) {
                    // Best-effort insert; still proceed with offline scan & alert
                }
            }

            // 2. Run 100% offline PH scam evaluation (<2ms)
            val result = OfflineScamEvaluator.evaluate(body)

            // 3. Notify live Flutter UI if open
            MainActivity.emitLiveSmsEvent(
                mapOf(
                    "sender" to sender,
                    "body" to body,
                    "timestamp" to timestamp,
                    "score" to result.score,
                    "level" to result.level,
                    "reasons" to result.topReasons
                )
            )

            // 4. Fire offline alert notification for flagged scams (or normal message when default SMS)
            if (autoAlertEnabled && (result.level == "high" || result.level == "medium")) {
                showScamAlertNotification(context, sender, body, result)
            } else if (isDefaultSms) {
                showRegularSmsNotification(context, sender, body)
            }
        }
    }

    private fun isDefaultSmsApp(context: Context): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val roleManager = context.getSystemService(RoleManager::class.java)
                if (roleManager != null && roleManager.isRoleAvailable(RoleManager.ROLE_SMS)) {
                    return roleManager.isRoleHeld(RoleManager.ROLE_SMS)
                }
            }
            Telephony.Sms.getDefaultSmsPackage(context) == context.packageName
        } catch (_: Exception) {
            try {
                Telephony.Sms.getDefaultSmsPackage(context) == context.packageName
            } catch (_: Exception) {
                false
            }
        }
    }

    private fun canPostNotifications(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            return ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
        }
        return true
    }

    private fun showScamAlertNotification(
        context: Context,
        sender: String,
        body: String,
        result: QuickScanResult
    ) {
        if (!canPostNotifications(context)) return
        ensureNotificationChannels(context)

        val displaySender = resolveContactName(context, sender) ?: sender

        val tapIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_ALERT_SMS_BODY, body)
            putExtra(EXTRA_ALERT_SMS_SENDER, sender)
        }
        val reqCode = (sender.hashCode() * 31 + body.hashCode()) and 0x7FFFFFFF
        val pendingIntent = PendingIntent.getActivity(
            context,
            reqCode,
            tapIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val title = if (result.level == "high") {
            "High scam risk (${result.score}/100) from $displaySender"
        } else {
            "Suspicious text (${result.score}/100) from $displaySender"
        }
        val summary = if (result.topReasons.isNotEmpty()) {
            "${result.topReasons.joinToString(" · ")} — Tap to inspect offline."
        } else {
            "Hinto Muna flagged this message offline. Tap to inspect."
        }

        val notification = NotificationCompat.Builder(context, CHANNEL_SCAM_ALERTS)
            .setSmallIcon(R.drawable.ic_splash_mark)
            .setContentTitle(title)
            .setContentText(summary)
            .setStyle(NotificationCompat.BigTextStyle().bigText("$summary\n\n\"${body.take(140)}\""))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        try {
            NotificationManagerCompat.from(context).notify(reqCode, notification)
        } catch (_: SecurityException) {
            // Permission revoked mid-flight
        }
    }

    private fun showRegularSmsNotification(
        context: Context,
        sender: String,
        body: String
    ) {
        if (!canPostNotifications(context)) return
        ensureNotificationChannels(context)

        val displaySender = resolveContactName(context, sender) ?: sender

        val tapIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_ALERT_SMS_SENDER, sender)
        }
        val reqCode = sender.hashCode() and 0x7FFFFFFF
        val pendingIntent = PendingIntent.getActivity(
            context,
            reqCode,
            tapIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(context, CHANNEL_MESSAGES)
            .setSmallIcon(R.drawable.ic_splash_mark)
            .setContentTitle(displaySender)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        try {
            NotificationManagerCompat.from(context).notify(reqCode, notification)
        } catch (_: SecurityException) {
            // Ignore
        }
    }
}
