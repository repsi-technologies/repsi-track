package app.repsi.repsi_track

import android.content.Context
import android.os.Bundle
import androidx.activity.OnBackPressedCallback
import io.flutter.embedding.android.FlutterFragment
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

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
