package app.repsi.repsi_track

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.PowerManager
import androidx.activity.OnBackPressedCallback
import io.flutter.embedding.android.FlutterFragment
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity: the health plugin needs it to show Health Connect's
// permission screen (ADR-016). Behaves like FlutterActivity otherwise.
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Back on the last screen puts the app in the background, like Home.
        // Closing the activity instead would end the app's UI mid-ride
        // (docs/04). Added before super.onCreate so Flutter's own callback,
        // added later, has priority and back navigation inside the app is
        // unchanged.
        onBackPressedDispatcher.addCallback(object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                moveTaskToBack(true)
            }
        })
        super.onCreate(savedInstanceState)
        // Flutter attaches its screen only during onStart, after Android has
        // told everyone that the app is visible. Plugins that wait for that
        // news, like the map, would believe the app is hidden and draw nothing
        // until the rider leaves the app and comes back. Attaching here is
        // what a plain FlutterActivity does.
        supportFragmentManager.executePendingTransactions()
        if (savedInstanceState == null) explainHealthAccess(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        explainHealthAccess(intent)
    }

    /** Health Connect's "why does this app want this?" opens the policy. */
    private fun explainHealthAccess(intent: Intent?) {
        if (intent?.action != "androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE" &&
            intent?.action != "android.intent.action.VIEW_PERMISSION_USAGE"
        ) return
        try {
            startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse("https://track.repsi.app/privacy/#health"))
            )
        } catch (_: ActivityNotFoundException) {
            // No browser: the app itself opens, with the policy under About.
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val power = applicationContext.getSystemService(POWER_SERVICE) as PowerManager
        val app = packageName
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.repsi.track/battery")
            .setMethodCallHandler { call, result ->
                if (call.method == "unrestricted") {
                    result.success(power.isIgnoringBatteryOptimizations(app))
                } else {
                    result.notImplemented()
                }
            }
    }

    /** The default fragment's setup, in one that outlives the UI mid-ride. */
    override fun createFlutterFragment(): FlutterFragment {
        val default = super.createFlutterFragment()
        return RideFlutterFragment().apply { arguments = default.arguments }
    }

    /** The engine of a ride still recording, or null for a normal start. */
    override fun provideFlutterEngine(context: Context): FlutterEngine? =
        RideFlutterFragment.takeKeptEngine()
}
