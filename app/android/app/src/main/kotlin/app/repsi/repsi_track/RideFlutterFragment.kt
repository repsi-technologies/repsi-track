package app.repsi.repsi_track

import android.app.ActivityManager
import android.content.Context
import io.flutter.embedding.android.FlutterFragment
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache

/**
 * Keeps the Flutter engine running when the UI goes away during a ride.
 *
 * Swiping the app away from Recents destroys the activity. By default that
 * destroys the engine, and with it the GPS stream and its foreground service,
 * so recording would end without a word (docs/04, field test 5). While the
 * ride service runs, the engine is kept for the next activity instead; with no
 * ride recording, nothing changes.
 */
class RideFlutterFragment : FlutterFragment() {
    private var keepEngine = false

    override fun shouldDestroyEngineWithHost(): Boolean = !keepEngine

    override fun onDetach() {
        val engine = flutterEngine
        if (engine != null && isRideRecording(requireContext())) {
            keepEngine = true
            FlutterEngineCache.getInstance().put(ENGINE_ID, engine)
        }
        super.onDetach()
    }

    /** The app's only foreground service is geolocator's ride service. */
    @Suppress("DEPRECATION") // Deprecated for other apps; still lists our own.
    private fun isRideRecording(context: Context): Boolean {
        val manager =
            context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        return manager.getRunningServices(Int.MAX_VALUE).any {
            it.foreground && it.service.packageName == context.packageName
        }
    }

    companion object {
        private const val ENGINE_ID = "ride"

        /**
         * Hands the kept engine over once. A second activity must start its own
         * engine: Flutter crashes when two share one.
         */
        fun takeKeptEngine(): FlutterEngine? {
            val cache = FlutterEngineCache.getInstance()
            return cache.get(ENGINE_ID)?.also { cache.remove(ENGINE_ID) }
        }
    }
}
