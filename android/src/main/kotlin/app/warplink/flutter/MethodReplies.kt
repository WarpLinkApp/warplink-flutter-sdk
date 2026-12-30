package app.warplink.flutter

import app.warplink.ReferralClaimResult
import app.warplink.TetherReadResult
import app.warplink.TrialStartedResult
import app.warplink.WarpLinkDeepLink
import io.flutter.plugin.common.MethodChannel

/**
 * Writes method channel replies on the main thread, and nothing after [close].
 *
 * A detached engine never answers a call that was still open (contract section 7).
 */
class MethodReplies(private val main: MainThread) {
    @Volatile
    private var closed = false

    fun close() {
        closed = true
    }

    fun success(result: MethodChannel.Result, value: Any?) {
        main.run { if (!closed) result.success(value) }
    }

    fun error(result: MethodChannel.Result, error: Throwable) {
        val mapped = error.toChannelError()
        main.run { if (!closed) result.error(mapped.code, mapped.message, mapped.details) }
    }

    fun notImplemented(result: MethodChannel.Result) {
        main.run { if (!closed) result.notImplemented() }
    }

    /** Replies with the claim map or the mapped error of [outcome]. */
    fun claim(result: MethodChannel.Result, outcome: Result<ReferralClaimResult>) {
        outcome.fold(
            onSuccess = { success(result, it.toChannelMap()) },
            onFailure = { error(result, it) }
        )
    }

    /** Replies with the trial answer's wire value or the mapped error of [outcome]. */
    fun trial(result: MethodChannel.Result, outcome: Result<TrialStartedResult>) {
        outcome.fold(
            onSuccess = { success(result, it.wireValue) },
            onFailure = { error(result, it) }
        )
    }

    /** Replies with the Tether read map or the mapped error of [outcome]. */
    fun tether(result: MethodChannel.Result, outcome: Result<TetherReadResult>) {
        outcome.fold(
            onSuccess = { success(result, it.toChannelMap()) },
            onFailure = { error(result, it) }
        )
    }

    /** Replies `null` on success, or with the mapped error of [outcome]. */
    fun unit(result: MethodChannel.Result, outcome: Result<Unit>) {
        outcome.fold(
            onSuccess = { success(result, null) },
            onFailure = { error(result, it) }
        )
    }

    /** Replies with the deep link map, `null`, or the mapped error of [outcome]. */
    fun link(result: MethodChannel.Result, outcome: Result<WarpLinkDeepLink?>) {
        outcome.fold(
            onSuccess = { success(result, it?.toChannelMap()) },
            onFailure = { error(result, it) }
        )
    }
}
