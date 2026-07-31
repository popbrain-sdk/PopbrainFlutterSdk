package ads.popbrain.sdk.flutter

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

/**
 * Legacy `INSTALL_REFERRER` broadcast path.
 *
 * Google Play stopped sending this in March 2020 — it is retained only for alternative stores
 * that still broadcast it. The manifest restricts it to senders holding INSTALL_PACKAGES, so
 * an arbitrary app on the device cannot forge a referrer and claim credit for an organic
 * install.
 *
 * The broadcast can arrive with no Flutter engine running, so there is no Dart to hand it to
 * and no way to make a network call through the SDK's own stack. The receiver therefore does
 * the minimum: it parks the raw referrer, and `PopbrainCore` consumes it on the next
 * `initialize()`. The `referrer_processed` guard is what stops this path and the Play Install
 * Referrer path from reporting the same conversion twice.
 */
class InstallReferrerReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION) return

        try {
            val prefs = PopbrainPrefs.get(context)
            if (prefs.getBoolean(PopbrainPrefs.KEY_REFERRER_PROCESSED, false)) return

            val referrer = intent.getStringExtra("referrer")
            if (referrer.isNullOrEmpty()) return

            prefs.edit()
                .putString(PopbrainPrefs.KEY_BROADCAST_REFERRER, referrer)
                .apply()
        } catch (e: Exception) {
            Log.e(TAG, "Failed to handle install referrer broadcast", e)
        }
    }

    private companion object {
        const val ACTION = "com.android.vending.INSTALL_REFERRER"
        const val TAG = "PopbrainSDK"
    }
}
