package app.warplink.flutter

import app.warplink.TrialStartedResult
import app.warplink.WarpLinkError
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import kotlin.test.Test
import kotlin.test.assertEquals

/** The free trial channel method: WL-S78 on the Flutter plugin. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35])
class TrialMethodsTest {
    private val harness = ProcessHarness()
    private val sdk = harness.sdk
    private val engine = harness.newEngine()

    @Test
    fun `WL-S78 the trial forwards the user id and replies each wire value`() {
        val answers =
            TrialStartedResult.entries.map {
                sdk.trialOutcome = Result.success(it)
                engine.call("trialStarted", mapOf("userId" to "user-42"))
            }

        assertEquals(listOf("counted", "already_counted", "not_counted"), answers)
        assertEquals(List(answers.size) { "user-42" }, sdk.trials)
    }

    @Test
    fun `WL-S78 a refusal replies the mapped error`() {
        sdk.trialOutcome = Result.failure(WarpLinkError.NotConfigured)

        assertEquals("error:E_NOT_CONFIGURED", engine.call("trialStarted", mapOf("userId" to "u")))
    }

    @Test
    fun `WL-S78 a missing or non-text user id reaches native as an empty string`() {
        engine.call("trialStarted")
        engine.call("trialStarted", mapOf("userId" to 5))

        assertEquals(listOf("", ""), sdk.trials)
    }
}
