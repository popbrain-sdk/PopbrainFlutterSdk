package ads.popbrain.sdk.flutter

import ads.popbrain.sdk.PopbrainAdsSDK
import ads.popbrain.sdk.PopbrainAnalyticsManager
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/**
 * Bridges the Dart API onto the native Popbrain Ads SDK.
 *
 * This class holds no attribution logic of its own — referrer reading, install reporting,
 * event queueing and retries all stay in the native SDK, which starts itself from its own
 * ContentProvider before Flutter is even attached.
 */
class PopbrainAdsSdkPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {

    private var channel: MethodChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        // SdkInitProvider has normally already run by this point — a ContentProvider's
        // onCreate fires before the host app's first frame. initialize() is idempotent, so
        // this call is a safety net for hosts whose build strips the provider out of the
        // merged manifest, not a second initialisation.
        PopbrainAdsSDK.initialize(binding.applicationContext)

        channel = MethodChannel(binding.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler(this@PopbrainAdsSdkPlugin)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "trackEvent" -> {
                val eventName = call.argument<String>("eventName")
                if (eventName == null) {
                    result.error(ERROR_INVALID_ARGUMENT, "eventName is required", null)
                    return
                }
                PopbrainAdsSDK.trackEvent(eventName, normalizeParams(call.argument("params")))
                result.success(null)
            }

            "getClickId" -> result.success(PopbrainAdsSDK.getClickId())

            "setAdvertiserId" -> {
                val advertiserId = call.argument<String>("advertiserId")
                if (advertiserId == null) {
                    result.error(ERROR_INVALID_ARGUMENT, "advertiserId is required", null)
                    return
                }
                PopbrainAdsSDK.setAdvertiserId(advertiserId)
                result.success(null)
            }

            "setLoggingEnabled" -> {
                PopbrainAdsSDK.setLoggingEnabled(call.argument<Boolean>("enabled") == true)
                result.success(null)
            }

            "initAnalytics" -> {
                val clickId = call.argument<String>("clickId")
                if (clickId == null) {
                    result.error(ERROR_INVALID_ARGUMENT, "clickId is required", null)
                    return
                }
                PopbrainAnalyticsManager.initAnalytics(
                    clickId,
                    call.argument<String>("advertiserId")
                )
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    /**
     * Nulls are dropped because the native signature is `Map<String, Any>`, and Dart maps
     * routinely carry nulls for absent optional fields.
     */
    private fun normalizeParams(params: Map<String, Any?>?): Map<String, Any>? {
        if (params == null) return null
        val normalized = HashMap<String, Any>(params.size)
        for ((key, value) in params) {
            if (value != null) normalized[key] = normalizeValue(value)
        }
        return normalized
    }

    /**
     * Converts nested containers into org.json types.
     *
     * The native SDK serialises each param with `JSONObject.put(String, Object)`, which does
     * not wrap collections — it stores the object as-is and later calls `toString()` on it.
     * A nested Dart map would therefore reach the server as Java's `{a=1}` rather than
     * `{"a":1}`. Wrapping the containers here is what makes nested params actually usable.
     */
    private fun normalizeValue(value: Any): Any = when (value) {
        is Map<*, *> -> JSONObject().apply {
            for ((key, nested) in value) {
                if (key is String && nested != null) put(key, normalizeValue(nested))
            }
        }

        is List<*> -> JSONArray().apply {
            for (nested in value) {
                if (nested != null) put(normalizeValue(nested))
            }
        }

        else -> value
    }

    private companion object {
        const val CHANNEL = "ads.popbrain.sdk/popbrain_ads_sdk"
        const val ERROR_INVALID_ARGUMENT = "INVALID_ARGUMENT"
    }
}