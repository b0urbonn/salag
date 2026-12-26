package ph.pixel6.hinto_muna

import android.Manifest
import android.app.Service
import android.app.role.RoleManager
import android.content.BroadcastReceiver
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.IBinder
import android.provider.Telephony
import android.telephony.SmsManager
import android.telephony.SubscriptionManager
import androidx.core.content.ContextCompat

/**
 * Required by Android OS for Default SMS App (`RoleManager.ROLE_SMS`) eligibility.
 */
class MmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // Offline-first SMS guardian: MMS push receiver registered for ROLE_SMS compliance.
    }
}

/**
 * Required by Android OS for Default SMS App (`RoleManager.ROLE_SMS`) eligibility
 * to handle quick "Respond via message" from incoming calls.
 */
class HeadlessSmsSendService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == "android.intent.action.RESPOND_VIA_MESSAGE" &&
            isDefaultSmsApp() &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.SEND_SMS) ==
                PackageManager.PERMISSION_GRANTED
        ) {
            val message = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()
            val recipient = intent.data?.schemeSpecificPart
                ?.substringBefore('?')
                ?.trim()
            if (!message.isNullOrEmpty() && !recipient.isNullOrEmpty()) {
                try {
                    val smsManager = resolveSmsManager()
                    if (smsManager != null) {
                        val parts = smsManager.divideMessage(message)
                        if (parts.size > 1) {
                            smsManager.sendMultipartTextMessage(recipient, null, parts, null, null)
                        } else {
                            smsManager.sendTextMessage(recipient, null, message, null, null)
                        }
                        try {
                            val values = ContentValues().apply {
                                put(Telephony.Sms.ADDRESS, recipient)
                                put(Telephony.Sms.BODY, message)
                                put(Telephony.Sms.DATE, System.currentTimeMillis())
                                put(Telephony.Sms.READ, 1)
                                put(Telephony.Sms.SEEN, 1)
                                put(Telephony.Sms.TYPE, Telephony.Sms.MESSAGE_TYPE_SENT)
                            }
                            contentResolver.insert(Telephony.Sms.Sent.CONTENT_URI, values)
                        } catch (_: Exception) {
                            // Best effort persistence into Telephony Sent inbox
                        }
                    }
                } catch (_: Exception) {
                    // Best effort
                }
            }
        }
        stopSelf(startId)
        return START_NOT_STICKY
    }

    private fun isDefaultSmsApp(): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val roleManager = getSystemService(RoleManager::class.java)
                if (roleManager != null && roleManager.isRoleAvailable(RoleManager.ROLE_SMS)) {
                    return roleManager.isRoleHeld(RoleManager.ROLE_SMS)
                }
            }
            Telephony.Sms.getDefaultSmsPackage(this) == packageName
        } catch (_: Exception) {
            false
        }
    }

    private fun resolveSmsManager(): SmsManager? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val base = getSystemService(SmsManager::class.java)
                val defaultSubId = SubscriptionManager.getDefaultSmsSubscriptionId()
                if (base != null && defaultSubId != SubscriptionManager.INVALID_SUBSCRIPTION_ID) {
                    base.createForSubscriptionId(defaultSubId)
                } else {
                    base
                }
            } else {
                @Suppress("DEPRECATION")
                SmsManager.getDefault()
            }
        } catch (_: Exception) {
            null
        }
    }
}
