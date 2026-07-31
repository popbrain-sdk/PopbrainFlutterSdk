package ads.popbrain.sdk.flutter

import android.content.Context
import android.content.SharedPreferences

/**
 * The SDK's durable key/value store.
 *
 * The file name and keys deliberately match the native Android SDK's, so an app switching from
 * the Kotlin SDK to this plugin keeps `referrer_processed` and `install_reported` and does not
 * report the same install a second time.
 */
internal object PopbrainPrefs {

    private const val PREFS_NAME = "popbrain_sdk_prefs"

    const val KEY_REFERRER_PROCESSED = "referrer_processed"
    const val KEY_BROADCAST_REFERRER = "broadcast_referrer"

    fun get(context: Context): SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun readAll(context: Context): Map<String, Any?> {
        val out = HashMap<String, Any?>()
        for ((key, value) in get(context).all) {
            when (value) {
                is String, is Boolean, is Int, is Long -> out[key] = value
                // StandardMessageCodec has no Float; Dart reads these as num anyway.
                is Float -> out[key] = value.toDouble()
                // Anything else (a StringSet, say) has no codec representation and is not
                // something this SDK writes. Skipping keeps the reply encodable instead of
                // failing the whole load.
                else -> Unit
            }
        }
        return out
    }

    fun write(context: Context, changes: Map<*, *>) {
        val editor = get(context).edit()
        for ((key, value) in changes) {
            if (key !is String) continue
            when (value) {
                null -> editor.remove(key)
                is String -> editor.putString(key, value)
                is Boolean -> editor.putBoolean(key, value)
                is Int -> editor.putInt(key, value)
                is Long -> editor.putLong(key, value)
                is Double -> editor.putFloat(key, value.toFloat())
                else -> editor.putString(key, value.toString())
            }
        }
        editor.apply()
    }
}
