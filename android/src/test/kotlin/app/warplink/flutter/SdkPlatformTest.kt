package app.warplink.flutter

import android.app.Activity
import org.junit.After
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import kotlin.test.Test
import kotlin.test.assertTrue

/**
 * Runs the real native SDK behind the plugin, against a loopback API, and reads
 * what it sent on the wire.
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35])
class SdkPlatformTest {
    private val api = LoopbackApi("{}")
    private val harness = ProcessHarness(native = AndroidNativeSdk())
    private val engine = harness.newEngine()

    @After
    fun tearDown() = api.close()

    @Test
    fun `WL-S77 an attribution request from the plugin names flutter as its sdk platform`() {
        engine.configure(mapOf("apiEndpoint" to api.baseUrl, "debugLogging" to false))
        // The native check waits for a visible Activity.
        Robolectric.buildActivity(Activity::class.java).setup()

        engine.callAsync("checkDeferredDeepLink")
        idleMainLooperUntil { api.attributionBodies().isNotEmpty() }

        val bodies = api.attributionBodies()
        assertTrue(bodies.all { it.contains("\"sdk_platform\":\"flutter\"") }, bodies.toString())
    }

    private fun LoopbackApi.attributionBodies() =
        requestBodies.filter { it.contains("\"fingerprint_version\"") }
}
