package ph.pixel6.hinto_muna

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Bundle
import android.util.Log

/**
 * Transparent trampoline Activity for the Floating Bubble's "Start
 * detection" action.
 *
 * MediaProjection consent (`createScreenCaptureIntent`) must be launched
 * via `startActivityForResult` from an Activity to receive the result — a
 * Service cannot. This Activity has no UI (translucent theme), so the user
 * stays inside the app they were already using while Android shows its own
 * screen-capture consent dialog. On consent it hands off to
 * [CallGuardService] exactly like the in-app flow, and consumes one
 * Deepfake daily-quota slot natively (the Dart-side quota counter shares
 * the same SharedPreferences keys).
 */
class GuardiaProjectionConsentActivity : Activity() {

    companion object {
        private const val TAG = "GuardiaProjectionConsent"
        private const val REQ_MEDIA_PROJECTION = 7411
        private const val KEY_CONSENT_LAUNCHED = "consent_launched"
    }

    private var consentLaunched = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        suppressTransition()

        consentLaunched = savedInstanceState?.getBoolean(KEY_CONSENT_LAUNCHED, false) ?: false
        if (consentLaunched) {
            return
        }

        if (CallGuardService.isRunning()) {
            finish()
            return
        }
        val projectionManager =
            getSystemService(Context.MEDIA_PROJECTION_SERVICE) as? MediaProjectionManager
        if (projectionManager == null) {
            finish()
            return
        }
        try {
            consentLaunched = true
            @Suppress("DEPRECATION")
            startActivityForResult(
                projectionManager.createScreenCaptureIntent(),
                REQ_MEDIA_PROJECTION,
            )
        } catch (e: Exception) {
            Log.w(TAG, "Failed to launch MediaProjection consent dialog", e)
            finish()
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putBoolean(KEY_CONSENT_LAUNCHED, consentLaunched)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_MEDIA_PROJECTION &&
            resultCode == RESULT_OK &&
            data != null
        ) {
            try {
                CallGuardService.start(this, resultCode, data)
                GuardiaBubbleService.recordDeepfakeScanUse(this)
            } catch (e: Exception) {
                Log.w(TAG, "Failed to start CallGuardService after MediaProjection consent", e)
            }
        }
        finish()
    }

    override fun finish() {
        super.finish()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            @Suppress("DEPRECATION")
            overridePendingTransition(0, 0)
        }
    }

    private fun suppressTransition() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            overrideActivityTransition(OVERRIDE_TRANSITION_OPEN, 0, 0)
            overrideActivityTransition(OVERRIDE_TRANSITION_CLOSE, 0, 0)
        } else {
            @Suppress("DEPRECATION")
            overridePendingTransition(0, 0)
        }
    }
}
