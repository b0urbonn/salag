package ph.pixel6.hinto_muna

import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.IBinder
import android.telephony.SmsManager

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
        if (intent?.action == "android.intent.action.RESPOND_VIA_MESSAGE") {
            val message = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()
            val recipient = intent.data?.schemeSpecificPart
                ?.substringBefore('?')
                ?.trim()
            if (!message.isNullOrEmpty() && !recipient.isNullOrEmpty()) {
                try {
                    val smsManager = getSystemService(SmsManager::class.java)
                    smsManager?.sendTextMessage(recipient, null, message, null, null)
                } catch (_: Exception) {
                    // Best effort
                }
            }
        }
        stopSelf(startId)
        return START_NOT_STICKY
    }
}
