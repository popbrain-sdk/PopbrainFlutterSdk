package ads.popbrain.sdk.flutter

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.android.installreferrer.api.InstallReferrerClient
import com.android.installreferrer.api.InstallReferrerStateListener
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean

/**
 * The only part of this SDK that has to be native.
 *
 * Attribution parsing, install reporting, the event queue, retries and the retry-vs-give-up
 * decision all live in Dart. Three things cannot: binding to the Play Install Referrer
 * service, a key/value store the broadcast receiver can also reach with no engine running,
 * and the receiver itself.
 */
class PopbrainAdsSdkPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {

    private var channel: MethodChannel? = null
    private var context: Context? = null

    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler(this@PopbrainAdsSdkPlugin)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        context = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val context = this.context
        if (context == null) {
            result.error(ERROR_DETACHED, "Plugin is detached from the engine", null)
            return
        }

        when (call.method) {
            "fetchInstallReferrer" -> fetchInstallReferrer(context, result)

            "loadState" -> result.success(PopbrainPrefs.readAll(context))

            "saveState" -> {
                val changes = call.arguments as? Map<*, *>
                if (changes == null) {
                    result.error(ERROR_INVALID_ARGUMENT, "saveState expects a map", null)
                    return
                }
                PopbrainPrefs.write(context, changes)
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    /**
     * Replies with `{"referrer": "…"}` on success, or `{"reason": "…"}` when the referrer
     * could not be read *this time*.
     *
     * The distinction matters: unavailable is not organic. A transient Play Store failure must
     * leave the Dart side free to retry on the next launch rather than writing the user off as
     * an organic install forever.
     */
    private fun fetchInstallReferrer(context: Context, result: MethodChannel.Result) {
        val client = try {
            InstallReferrerClient.newBuilder(context).build()
        } catch (e: Exception) {
            replyUnavailable(result, "client build failed: ${e.message}")
            return
        }

        // The Play service can invoke the listener more than once (setup finished, then a
        // disconnect), and a MethodChannel.Result may only be answered once.
        val delivered = AtomicBoolean(false)

        try {
            client.startConnection(object : InstallReferrerStateListener {

                override fun onInstallReferrerSetupFinished(responseCode: Int) {
                    if (!delivered.compareAndSet(false, true)) return

                    // Resolve first, reply afterwards. Replying inside the try would let any
                    // downstream failure fall into catch and send a second reply.
                    var referrer: String? = null
                    var failure: String? = null

                    try {
                        if (responseCode == InstallReferrerClient.InstallReferrerResponse.OK) {
                            referrer = client.installReferrer.installReferrer
                        } else {
                            failure = "responseCode=$responseCode"
                        }
                    } catch (e: Exception) {
                        failure = "referrer read failed: ${e.message}"
                    } finally {
                        try {
                            client.endConnection()
                        } catch (_: Exception) {
                            // Closing is best effort; the reply below is what matters.
                        }
                    }

                    val value = referrer
                    if (value != null) {
                        replyReferrer(result, value)
                    } else {
                        replyUnavailable(result, failure ?: "unknown")
                    }
                }

                override fun onInstallReferrerServiceDisconnected() {
                    // Without this the reply never arrives when the service drops before setup
                    // completes, and the Dart future stays pending for the life of the app.
                    if (delivered.compareAndSet(false, true)) {
                        replyUnavailable(result, "service disconnected before setup finished")
                    }
                }
            })
        } catch (e: Exception) {
            if (delivered.compareAndSet(false, true)) {
                replyUnavailable(result, "startConnection failed: ${e.message}")
            }
        }
    }

    private fun replyReferrer(result: MethodChannel.Result, referrer: String) {
        onMain { result.success(mapOf("referrer" to referrer)) }
    }

    private fun replyUnavailable(result: MethodChannel.Result, reason: String) {
        onMain { result.success(mapOf("reason" to reason)) }
    }

    /** A MethodChannel.Result must be answered on the main thread. */
    private fun onMain(action: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) action() else mainHandler.post(action)
    }

    private companion object {
        const val CHANNEL = "ads.popbrain.sdk/popbrain_ads_sdk"
        const val ERROR_DETACHED = "DETACHED"
        const val ERROR_INVALID_ARGUMENT = "INVALID_ARGUMENT"
    }
}
