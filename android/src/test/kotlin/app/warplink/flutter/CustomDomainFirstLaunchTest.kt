package app.warplink.flutter

import android.app.Activity
import android.app.Application
import app.warplink.WarpLink
import app.warplink.WarpLinkDeepLink
import app.warplink.WarpLinkOptions
import org.junit.After
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowLooper
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * Runs the real native SDK behind the plugin, against a loopback API that
 * never validates the key, so no server answer can have taught it the domain.
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35], application = CustomDomainFirstLaunchTest.CountingApplication::class)
class CustomDomainFirstLaunchTest {
    private val api = LoopbackApi(RESOLVE_JSON)
    private val native = RecordingNativeSdk(AndroidNativeSdk())
    private val harness = ProcessHarness(native = native)
    private val engine = harness.newEngine()

    @After
    fun tearDown() = api.close()

    @Test
    fun `WL-S08 a custom domain link launched before configure resolves through the ledger`() {
        engine.launchActivity(viewIntent(LINK))
        val arrival = engine.pending().single()
        assertEquals(LINK, arrival["url"])
        assertEquals(false, engine.call("isWarpLinkUrl", mapOf("url" to LINK)))

        engine.configure(
            mapOf(
                "apiEndpoint" to api.baseUrl,
                "debugLogging" to false,
                "linkDomains" to listOf(HOST)
            )
        )

        assertEquals(true, engine.call("isWarpLinkUrl", mapOf("url" to LINK)))
        val reply = engine.callAsync("resolveArrival", mapOf("arrivalId" to arrival["arrivalId"]))
        idleMainLooperUntil { reply.answered }
        val link = reply.value as Map<*, *>
        assertEquals("https://example.com", link["destination"])
        assertTrue(api.requestLines.any { it.contains("/links/resolve/abc123?domain=$HOST") })
    }

    @Test
    fun theNativeSdkNeverHandlesALaunchLinkOnItsOwn() {
        val callbacksBefore = counting().launchCallbacks.size

        engine.configure(automaticHandlingOff())
        launchAfterConfigure()
        engine.newIntent("https://$AUTOMATIC_HOST/abc123")
        engine.pending()
        ShadowLooper.idleMainLooper()

        assertEquals(0, native.handledLinks.size, "the plugin handed a link to the native resolver")
        assertEquals(callbacksBefore, counting().launchCallbacks.size, "native registered a launch handler")
        assertEquals(emptyList<String>(), launchResolveRequests())
    }

    @Test
    fun theSameLaunchIsHandledWhenNativeAutomaticHandlingIsOn() {
        val before = counting().launchCallbacks.size
        val delivered = mutableListOf<WarpLinkDeepLink>()

        WarpLink.configure(
            harness.app,
            VALID_KEY,
            WarpLinkOptions(
                apiEndpoint = api.baseUrl,
                automaticDeepLinks = true,
                automaticDeferredDeepLinks = false,
                linkDomains = listOf(AUTOMATIC_HOST),
                onLink = { result -> result.onSuccess { delivered.add(it) } }
            )
        )
        launchAfterConfigure()

        assertEquals(before + 1, counting().launchCallbacks.size)
        idleMainLooperUntil { launchResolveRequests().isNotEmpty() }
        assertEquals(1, launchResolveRequests().size)
        idleMainLooperUntil { delivered.isNotEmpty() }
        ShadowLooper.idleMainLooper()
        assertEquals(listOf(LINK_ID), delivered.map { it.linkId }, "onLink deliveries")
    }

    private fun counting() = harness.app as CountingApplication

    private fun automaticHandlingOff() =
        mapOf("apiEndpoint" to api.baseUrl, "linkDomains" to listOf(AUTOMATIC_HOST))

    /** Creates the Activity after native had its chance to register lifecycle callbacks. */
    private fun launchAfterConfigure() {
        val activity =
            Robolectric.buildActivity(Activity::class.java, viewIntent("https://$AUTOMATIC_HOST/abc123"))
                .setup()
                .get()
        engine.attachActivity(activity)
        ShadowLooper.idleMainLooper()
    }

    private fun launchResolveRequests() =
        api.requestLines.filter { it.contains("/links/resolve/abc123") }

    /**
     * Records the lifecycle callbacks the native launch handler registers. A launch
     * link is handled only through one, so the count is the synchronous record of
     * whether native handling is on. Callbacks of other native parts, such as the
     * foreground gate, are not launch handlers and are not counted.
     */
    class CountingApplication : Application() {
        val launchCallbacks = mutableListOf<ActivityLifecycleCallbacks>()

        override fun registerActivityLifecycleCallbacks(callback: ActivityLifecycleCallbacks) {
            if (callback.javaClass.name.contains("AutoLinkHandler")) launchCallbacks.add(callback)
            super.registerActivityLifecycleCallbacks(callback)
        }
    }

    /** Counts the links the plugin hands to the native resolver, at the moment it does. */
    private class RecordingNativeSdk(private val inner: NativeSdk) : NativeSdk by inner {
        val handledLinks = mutableListOf<String>()

        override fun handleDeepLink(url: String, callback: (Result<WarpLinkDeepLink>) -> Unit) {
            handledLinks.add(url)
            inner.handleDeepLink(url, callback)
        }
    }

    private companion object {
        const val AUTOMATIC_HOST = "automatic.example.test"
        const val HOST = "first-launch.example.test"
        const val LINK = "https://$HOST/abc123"
        const val LINK_ID = "550e8400-e29b-41d4-a716-446655440000"
        const val RESOLVE_JSON =
            """{"id":"550e8400-e29b-41d4-a716-446655440000","slug":"abc123","domain":"first-launch.example.test","destination_url":"https://example.com","ios_url":null,"android_url":"myapp://android/42","custom_params":{},"created_at":"2026-01-01T00:00:00.000Z"}"""
    }
}
