# API Reference

Complete reference for the public API of `warplink_flutter`. Import everything from one library:

```dart
import 'package:warplink_flutter/warplink_flutter.dart';
```

All methods run in the root isolate and work on iOS and Android only. On any other target they throw `UnsupportedError('WarpLink supports iOS and Android only')`.

## WarpLink

`WarpLink` is an `abstract final class` with static members. You never instantiate it.

### Methods

#### `configure`

Initializes the SDK. Call it once, from the `initState` of your root widget.

```dart
static Future<void> configure({
  required String apiKey,
  String apiEndpoint = defaultApiEndpoint,
  bool debugLogging = false,
  List<String> linkDomains = const <String>[],
  bool automaticDeepLinks = true,
  bool automaticDeferredDeepLinks = true,
  TetherReadMode tetherReadMode = TetherReadMode.pasteButton,
  WarpLinkListener? onLink,
})
```

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `apiKey` | `String` | required | An SDK key (`wl_live_` or `wl_test_` plus 32 alphanumeric characters), created under **Keys** > **SDK keys** |
| `apiEndpoint` | `String` | `https://api.warplink.app/v1` | API base URL |
| `debugLogging` | `bool` | `false` | Trace SDK behavior in the Xcode console and logcat |
| `linkDomains` | `List<String>` | `[]` | Your app's `yourapp.aplnk.to` subdomain and any custom domain. The SDK always knows `aplnk.to` |
| `automaticDeepLinks` | `bool` | `true` | Deliver cold-start and warm-start links to `onLink`. Only takes effect when `onLink` is set |
| `automaticDeferredDeepLinks` | `bool` | `true` | Run the install attribution check from `configure`. Runs with or without `onLink` |
| `tetherReadMode` | `TetherReadMode` | `pasteButton` | How the SDK gets a Tether code from the clipboard. See [`TetherReadMode`](#tetherreadmode). Android ignores it |
| `onLink` | `WarpLinkListener?` | `null` | The single sink for cold-start, warm-start, and deferred links |

**Behavior**

- A malformed key never throws. The SDK prints a warning (visible in release builds), delivers an `ErrorEvent` with `E_INVALID_API_KEY_FORMAT` to `onLink`, leaves the SDK unconfigured, and returns a completed future.
- With `onLink`, a native configuration failure arrives as an `ErrorEvent` and the future completes normally. Without `onLink`, the future completes with a `WarpLinkException`.
- An exception thrown by your `onLink` while `configure` delivers a rejected key or a configuration error propagates out of the future. For a link that arrives later, an exception from `onLink` surfaces as an uncaught error and does not stop the SDK. That link is not delivered again.
- The future completes when native configuration completes. It does not wait for the first cold-start or deferred delivery.
- Calling `configure` again replaces the earlier configuration and callback. Only the newest `onLink` receives links. A link that was still resolving goes to the newest callback and is not delivered twice.
- Calling `configure` again with the same key and the same options keeps the running session and does not configure the native SDK again. Only `onLink` is replaced. If the first-launch check has not finished and none is running, the call asks the native SDK for one more check, at most once a minute. The native SDK decides whether that sends a request.
- The deferred check starts after the launch link is delivered or dropped. A match reaches `onLink` once. A check that fails (for example offline) reaches `onLink` as an `ErrorEvent` and leaves the once-per-install gate open, so a later launch tries again, after a wait that grows with each failure.

#### `handleDeepLink`

Resolves a WarpLink URL to its destination.

```dart
static Future<WarpLinkDeepLink?> handleDeepLink(String url)
```

Throws a `WarpLinkException`, for example `WarpLinkInvalidUrlException` for a URL that is not a WarpLink link, `WarpLinkLinkNotFoundException`, or `WarpLinkNetworkException`. A manual call always makes its own request, and its answer goes to the caller alone. A call for a WarpLink URL supersedes an automatic tap that is still resolving.

```dart
try {
  final link = await WarpLink.handleDeepLink('https://yourapp.aplnk.to/abc123');
  if (link != null) navigateTo(link.destination);
} on WarpLinkException catch (error) {
  debugPrint('${error.wireCode}: ${error.message}');
}
```

#### `checkDeferredDeepLink`

Runs the deferred deep link check.

```dart
static Future<WarpLinkDeepLink?> checkDeferredDeepLink()
```

Returns the stored result on every call once attribution completed, and `null` for a confirmed no-match. A manual call that races the automatic check receives the same result, from one request.

```dart
final link = await WarpLink.checkDeferredDeepLink();
if (link != null && link.isDeferred) {
  navigateTo(link.deepLinkUrl ?? link.destination);
}
```

#### `getAttributionResult`

Reads the stored install attribution result.

```dart
static Future<AttributionResult?> getAttributionResult()
```

Returns `null` when there is none yet: no link matched, or the first-launch check has not finished (`getDeferredCheckStatus` tells the two apart). Throws `WarpLinkNotConfiguredException` before `configure`. A non-null but malformed native payload throws `WarpLinkDecodingException`, so "no attribution" and "the data could not be read" stay distinct.

#### `isAttributionComplete`

```dart
static Future<bool> isAttributionComplete()
```

`true` once the install check has finished with a definitive server answer, a match or a confirmed no-match. A failed check leaves it `false`.

#### `getDeferredCheckStatus`

```dart
static Future<DeferredCheckStatus> getDeferredCheckStatus()
```

Tells a check the SDK skipped from a check that found no match. It sends no request and comes from state stored on the device, so a relaunch keeps it. `state` is a `DeferredCheckState`:

| `state` | Meaning |
|---------|---------|
| `notChecked` | No check has finished and none is running. A failed check whose wait is over reads this too. |
| `checking` | A check is running, or waiting for the app to come on screen. |
| `matched` | The check finished and found a link. |
| `noMatch` | The check finished and found no link. |
| `waiting` | A check failed. No request is sent before `retryAt`, a `DateTime`. |
| `skippedOldInstall` | The install is older than 30 days by default, so no request is sent. |
| `stopped` | The SDK gave up, 3 days by default after the first failure. No request is sent. |

A `wl_test_` key never reports `waiting`, `skippedOldInstall` or `stopped`. A malformed native reply throws `WarpLinkDecodingException`.

#### `isConfigured`

```dart
static Future<bool> isConfigured()
```

`true` after a successful `configure`. `false` after a rejected key format.

#### `isWarpLinkUrl`

```dart
static Future<bool> isWarpLinkUrl(String url)
```

`true` when the host belongs to a known WarpLink domain and the path is exactly one segment. Never throws for a bad URL: an unparsable string returns `false`.

#### `sdkVersion`

```dart
static Future<String> sdkVersion()
```

The version the native SDK reports, for example `1.6.0`. This is the version sent on the wire, not the package version. The package constant is `warplinkFlutterVersion`.

#### `redeemInvitation`

```dart
static Future<WarpLinkDeepLink?> redeemInvitation(String text)
```

Redeems the invitation in `text`, which the person pasted. Pass the text as pasted: the native SDK decides whether it is an invitation and whether it has expired. This method never reads the clipboard.

Returns the matched link, or `null` when the text is not an invitation or matched nothing. Nothing is confirmed then, so do not tell the person a referral was applied. A refused invitation throws `WarpLinkServerException` with a message that says how to open the link again. A rejected SDK key throws `WarpLinkInvalidApiKeyException`, and a key made for another app throws `WarpLinkKeyAppMismatchException`. After a `WarpLinkNetworkException` the native SDK keeps the invitation and tries again on a later launch, a bounded number of times. That later result is delivered through `getAttributionResult()` and `claimReferral`, not through `onLink`. Onboarding does not need to wait on this call.

#### `claimReferral`

```dart
static Future<ReferralClaimResult> claimReferral(String installerId)
```

Claims the referral behind this install for the person who just signed up. `installerId` is your own stable id for that person, 1 to 128 characters. Calling again with the same id returns the same claim.

A `status` of `ReferralClaimStatus.none` is an ordinary answer: there was no referral to credit. The call throws only when it cannot reach the server, the key is refused, or `installerId` is empty or too long (`WarpLinkServerException` with `statusCode` 400).

A call made while the first-launch check is still open waits for it, up to 30 seconds, so do not block your next screen on the answer.

#### `signedUp`

```dart
static Future<ReferralClaimResult> signedUp(String userId)
```

Reports that a person created an account, so the signup counts for the link this install came from. Call it when the account is created, not at app launch or when an existing user signs in.

`userId` is your own stable id for that person, 1 to 128 characters. Use the same id you give `trialStarted`, never an email or other personal data. Calling again with the same id is safe.

It makes the same report as `claimReferral`, so use one of the two. The answer is a `ReferralClaimResult` and describes the referral, if a referral link led to the install. `none` means that there was no referral. It does not say whether the signup was counted.

The call fails for the same reasons as `trialStarted`. A call made while the first-launch check is still open waits for it, up to 30 seconds, so do not block your next screen on the answer.

#### `trialStarted`

```dart
static Future<TrialStartedResult> trialStarted(String userId)
```

Reports that a person started a free trial, so the trial counts for the link this install came from. Call it when the trial starts, not at app launch. `userId` is your own stable id for that person, 1 to 128 characters. Use the same id you give `signedUp`, never an email or other personal data. Calling again with the same id is safe.

| `TrialStartedResult` | Meaning |
|----------------------|---------|
| `counted` | The trial was counted. |
| `alreadyCounted` | The trial of this user was counted before. |
| `notCounted` | Nothing was counted: counting free trials is off for this app in the dashboard, or no WarpLink link led to this install. |

The call throws a `WarpLinkException` when the SDK is not configured, the key is refused, the server cannot be reached after its retries, or `userId` is empty or too long (`WarpLinkServerException` with `statusCode` 400). A call made while the first-launch check is still open waits for it, up to 30 seconds, so do not block your next screen on the answer.

#### `clearAttribution`

```dart
static Future<void> clearAttribution()
```

Forgets this install's attribution so the next first launch can be tested again: the cached match, the completed and attempted gates, and any held referral invitation. Server records are not deleted.

Test only. With a `wl_live_` key this does nothing and completes, so it can never erase a live install's attribution. With a `wl_test_` key and `automaticDeferredDeepLinks` on, a check in flight is discarded and a fresh check starts; its match reaches `onLink`.

Throws `WarpLinkNotConfiguredException` before `configure`, and `WarpLinkDecodingException`, with the message "Could not clear stored attribution data.", when a stored item could not be deleted and some state may remain. Calling again is safe.

#### `readTether`

```dart
static Future<TetherReadResult> readTether()
```

Reads the clipboard once, sends the Tether code it holds, and returns what happened. It works in every `TetherReadMode`. On iOS the system may show its paste alert, so call it after the person acts, not at launch. Android reads no clipboard and always returns `TetherNoCode(null)`.

A match is also stored as the attribution result. A failure throws a `WarpLinkException`, and the call throws `WarpLinkNotConfiguredException` before `configure`. Use a `switch` over the sealed [`TetherReadResult`](#tetherreadresult).

#### `lastTetherTestReceipt`

```dart
static Future<String?> lastTetherTestReceipt()
```

The receipt of the last test code (`wl1t_`) the server accepted, or `null`. A test code records nothing and holds a value only with a `wl_test_` key.

#### `onDeepLink`

```dart
static Stream<WarpLinkEvent> get onDeepLink
```

Every URL the app receives while it runs, resolved, for manual wiring. Emits a `LinkEvent` for a WarpLink link and an `ErrorEvent` for a failure, including `WarpLinkInvalidUrlException` for a foreign URL. Events are not deduplicated and are independent of `onLink`. The launch URL is not part of this stream: read it with `getInitialDeepLink`. A URL received before the first listener attaches is delivered when it does. The stream is a broadcast stream. Cancel your subscription to stop listening.

```dart
final subscription = WarpLink.onDeepLink.listen((event) {
  if (event case LinkEvent(:final deepLink)) {
    navigateTo(deepLink.destination);
  }
});
```

#### `getInitialDeepLink`

```dart
static Future<WarpLinkDeepLink?> getInitialDeepLink()
```

Takes the URL that launched the app, once, and resolves it. The second call returns `null`. With `automaticDeepLinks` and an `onLink` callback, the launch link goes to `onLink` and this returns `null`. With `automaticDeepLinks: false`, the URL waits until you read it here. If the call throws, call it again: the URL is still waiting. On iOS, a launch link that reaches the app only after it became active arrives on `onDeepLink` instead.

### Constants

| Name | Value | Description |
|------|-------|-------------|
| `defaultApiEndpoint` | `https://api.warplink.app/v1` | Default `apiEndpoint` |
| `warplinkFlutterVersion` | `1.6.0` | Version of the Dart package |

## Types

### `WarpLinkListener`

```dart
typedef WarpLinkListener = void Function(WarpLinkEvent event);
```

### Custom link domains

`linkDomains` lists the hosts that serve your links: your app's subdomain (`yourapp.aplnk.to`, shown in the dashboard) and any custom domain. The SDK always knows `aplnk.to`, which apps made before app subdomains also keep. Values are trimmed, lowercased, and reduced to their host natively. `www.` is kept. The SDK merges these sources: `aplnk.to`, the `linkDomains` list, the iOS `Info.plist` key `WarpLinkDomains` (an array of strings), the Android manifest `<meta-data android:name="app.warplink.DOMAINS">` (comma separated), and the verified-domain list the SDK fetches from the server and caches for offline launches. Declaring a domain in more than one place is safe.

Declaring a domain tells the SDK the link is yours. It does not make the OS open your app. The domain must also be verified in the dashboard, listed in your Associated Domains entitlement, and present in your Android intent filter.

### `WarpLinkEvent`

A sealed class. Either a `LinkEvent` or an `ErrorEvent`. Use a `switch` to handle both.

```dart
sealed class WarpLinkEvent {}

final class LinkEvent extends WarpLinkEvent {
  final WarpLinkDeepLink deepLink;
}

final class ErrorEvent extends WarpLinkEvent {
  final WarpLinkException error;
}
```

### `WarpLinkDeepLink`

A resolved WarpLink link.

| Property | Type | Description |
|----------|------|-------------|
| `linkId` | `String` | Identifier of the link in the dashboard |
| `destination` | `String` | The web destination URL |
| `deepLinkUrl` | `String?` | The in-app URL for this OS, or `null` when the link has none |
| `customParams` | `Map<String, Object?>` | On a direct tap, the query parameters of the link's destination URL, as strings. A first-launch match can carry none. Empty map when none. Unmodifiable |
| `isDeferred` | `bool` | `true` when the link came from the install attribution check rather than a tap in the running app |
| `matchType` | `MatchType?` | How the link was matched, or `null` when it was not matched at all |
| `matchConfidence` | `double?` | Confidence from 0 to 1, or `null` when not matched |
| `matchGuaranteed` | `bool` | `true` only for a deterministic match |
| `attributionId` | `String?` | Stable id of the attribution. The same on every replay of a match |
| `matchMethod` | `MatchMethod?` | How the match was made. `null` when not known |
| `evidenceClass` | `EvidenceClass?` | How strong the evidence is. `null` is never read as exact |
| `replayState` | `ReplayState?` | `original` for the first answer, `replayed` for a repeat |
| `capturedParams` | `Map<String, Object?>` | Link parameters captured at the tap. Empty map when none. Unmodifiable |
| `tappedAt` | `String?` | When the link was tapped, as the ISO 8601 text the server sent |

A link resolved by a tap has `isDeferred: false`, `matchType: MatchType.deterministic`, `matchConfidence: 1.0`, and `matchGuaranteed: true`. The class has value equality.

```dart
final productId = link.customParams['product_id'] as String?;
```

### `AttributionResult`

The stored result of the install attribution check.

| Property | Type | Description |
|----------|------|-------------|
| `linkId` | `String` | Identifier of the link that attributed the install |
| `matchType` | `MatchType` | How the install was matched |
| `matchConfidence` | `double` | Confidence from 0 to 1 |
| `matchGuaranteed` | `bool` | `true` only for a deterministic match |
| `isDeferred` | `bool` | `true` when the deferred check attributed the install |

`AttributionResult` carries the same six evidence properties as `WarpLinkDeepLink`: `attributionId`, `matchMethod`, `evidenceClass`, `replayState`, `capturedParams` and `tappedAt`.

### `MatchType`

```dart
enum MatchType { deterministic, probabilistic }
```

`deterministic` is an exact match: a tapped link, a Play Install Referrer match on Android, a referral invitation, or a Tether code (a short code copied to the clipboard on the way to the App Store). It has confidence 1.0 and is guaranteed. The iOS IDFV is a repeat check and never produces a match of its own. `probabilistic` is an estimated match from device signals. `matchGuaranteed` is false for probabilistic matches. `wireValue` holds the lowercase string.

> **Use `matchGuaranteed`, like `matchConfidence`, to pick a destination. It is not a credential.** A probabilistic match is an estimated match from device signals. Use it to route the user, not to identify them. Authenticate the user and check authorization separately before showing private data or doing anything sensitive, guaranteed match or not.

### `ReferralClaimResult`

The answer to `claimReferral`.

| Property | Type | Description |
|----------|------|-------------|
| `status` | `ReferralClaimStatus` | `claimed`, `flagged`, `ignored` or `none` |
| `referralId` | `String?` | Id of the referral. `null` when `status` is `none` |
| `linkId` | `String?` | The link the referral came from |
| `linkUrl` | `String?` | The short URL of that link |
| `matchMethod` | `MatchMethod?` | How the referral was matched |
| `isExact` | `bool` | `true` when the match rests on exact evidence |
| `matchConfidence` | `double?` | Confidence of an estimated match |
| `flags` | `List<String>` | Reasons the referral was flagged, for example `outside_window`. Empty when none |
| `duplicateOf` | `String?` | For `ignored`, the referral that already holds the credit |
| `updated` | `bool` | `true` when this call replaced an earlier estimate with an exact match |
| `replayState` | `ReplayState?` | `original` or `replayed` |

`flagged` is credited and marked for review. `ignored` is not credited again. The class has value equality. An unknown `status` reads as `none`.

### Evidence enums

```dart
enum MatchMethod { installToken, androidReferrer, referrer, deviceId, linkOpen, probabilistic }
enum EvidenceClass { exact, estimated, legacyLink }
enum ReplayState { original, replayed }
enum ReferralClaimStatus { claimed, flagged, ignored, none }
```

Each has a `wireValue` string (`install_token`, `legacy_link`, and so on) and a static `fromWire` that returns `null` for an unknown string.

### `TetherReadMode`

```dart
enum TetherReadMode { pasteButton, automatic, onCall }
```

`pasteButton` (default): the SDK never reads the clipboard by itself, and the person taps `WarpLinkPasteButton`. `automatic`: the SDK reads once during the first-launch check, and iOS may show its paste alert. `onCall`: the SDK reads only in `readTether()`. Each has a `wireValue` (`paste_button`, `automatic`, `on_call`).

### `TetherReadResult`

A sealed class. A failure is a thrown exception, never one of these.

| Subclass | Field | Meaning |
|----------|-------|---------|
| `TetherMatched` | `link` (`WarpLinkDeepLink`) | The code led to this link |
| `TetherNoCode` | `reason` (`TetherMissReason?`) | No code was read and nothing was sent. `null` on Android |
| `TetherUnusable` | none | A code was sent and led nowhere. Let the person continue |
| `TetherTest` | `receipt` (`String?`) | A test code reached the server and nothing was recorded |

A payload this version cannot decode is `TetherUnusable`. All four have value equality.

### `TetherMissReason`

```dart
enum TetherMissReason {
  pasteNotAllowed, clipboardEmpty, inAppBrowser, expired, otherApp, linkEnded, olderSdk,
}
```

The SDK reports `pasteNotAllowed`, `clipboardEmpty` and `olderSdk`. The server sets the others. Each has a `wireValue` and a static `fromWire` that returns `null` for an unknown string.

### `WarpLinkPasteButton`

```dart
const WarpLinkPasteButton({
  required ValueChanged<TetherReadResult> onResult,
  ValueChanged<WarpLinkException>? onError,
  double width = 160,
  double height = 44,
  Color? baseBackgroundColor,
  Color? baseForegroundColor,
  PasteButtonCornerStyle cornerStyle = PasteButtonCornerStyle.system,
  PasteButtonDisplayMode displayMode = PasteButtonDisplayMode.iconAndLabel,
})
```

The iOS system paste control. A tap reads the clipboard, sends the code and calls `onResult`, and iOS shows no paste alert. Dart never sees the pasted text. The widget takes no space on Android and below iOS 16, so keep your own way to continue next to it. `PasteButtonCornerStyle` is `system`, `fixed`, `small`, `medium`, `large` or `capsule`. `PasteButtonDisplayMode` is `iconAndLabel`, `iconOnly` or `labelOnly`.

## Error Types

### `WarpLinkException`

The base type of every error the SDK reports. It is a sealed class that implements `Exception`.

| Member | Type | Description |
|--------|------|-------------|
| `message` | `String` | Human-readable description |
| `code` | `WarpLinkErrorCode` | The machine-readable code |
| `wireCode` | `String` | The `E_*` string, for example `E_NETWORK_ERROR`. The same strings the iOS, Android, and React Native SDKs use |

An unknown code from the native layer becomes a `WarpLinkServerException`, matching the other SDKs.

### Subclasses

| Class | `wireCode` |
|-------|-----------|
| `WarpLinkNotConfiguredException` | `E_NOT_CONFIGURED` |
| `WarpLinkInvalidApiKeyFormatException` | `E_INVALID_API_KEY_FORMAT` |
| `WarpLinkInvalidApiKeyException` | `E_INVALID_API_KEY` |
| `WarpLinkKeyAppMismatchException` | `E_KEY_APP_MISMATCH` |
| `WarpLinkNetworkException` | `E_NETWORK_ERROR` |
| `WarpLinkServerException` | `E_SERVER_ERROR` |
| `WarpLinkInvalidUrlException` | `E_INVALID_URL` |
| `WarpLinkLinkNotFoundException` | `E_LINK_NOT_FOUND` |
| `WarpLinkPasswordRequiredException` | `E_PASSWORD_REQUIRED` |
| `WarpLinkDecodingException` | `E_DECODING_ERROR` |

`WarpLinkServerException` also has `statusCode`, the HTTP status when known and `null` when the failure had no response.

Because the hierarchy is sealed, a `switch` over a `WarpLinkException` is checked for exhaustiveness at compile time:

```dart
String describe(WarpLinkException error) => switch (error) {
  WarpLinkNotConfiguredException() => 'Call configure first',
  WarpLinkInvalidApiKeyFormatException() => 'Check the key format',
  WarpLinkInvalidApiKeyException() => 'Key rejected',
  WarpLinkKeyAppMismatchException() => 'Key belongs to another app',
  WarpLinkNetworkException() => 'No connection',
  WarpLinkServerException(:final statusCode) => 'Server error $statusCode',
  WarpLinkInvalidUrlException() => 'Not a WarpLink URL',
  WarpLinkLinkNotFoundException() => 'Link not found',
  WarpLinkPasswordRequiredException() => 'Open in a browser',
  WarpLinkDecodingException() => 'Update the app',
};
```

### `WarpLinkErrorCode`

An enum with one value per code: `notConfigured`, `invalidApiKeyFormat`, `invalidApiKey`, `keyAppMismatch`, `networkError`, `serverError`, `invalidUrl`, `linkNotFound`, `passwordRequired`, `decodingError`. Each has a `wireCode` string. `WarpLinkErrorCode.fromWire` finds a value for a wire string and returns `null` when unknown.

See [Error Handling](error-handling.md) for what causes each code and how to recover.

## Behavior notes

- **Foreign URLs are ignored by the automatic path.** They never reach `onLink`. `onDeepLink` still emits them as `WarpLinkInvalidUrlException` events.
- **Cold start, then the deferred check.** On a launch by link, the deferred check starts after the launch link is delivered or dropped.
- **Match window.** The window is set per link in the dashboard. There is no client-side setting.
- **Threading.** Results arrive on the main isolate. Background isolates are not supported.
- **Wire identity.** Requests carry the native identity (`WarpLink-iOS/<version>` or `WarpLink-Android/<version>`). The plugin adds no signal of its own.

## Delivery and limits

- **One delivery per tap.** `onLink` receives each tap once. A second tap on the same URL within 1.5 seconds counts as the same tap, on iOS and Android, and is not delivered again. A newer tap supersedes an older one that is still resolving: the older result never reaches `onLink`.
- **`onLink` and `onDeepLink`.** `onLink` is the automatic path and receives WarpLink links only. `onDeepLink` receives every URL the app is opened with and ignores the 1.5 second rule. A tap resolves once, and both see the same result. A superseded link still reaches `onDeepLink`.
- **`getInitialDeepLink`.** Returns the launch link when `automaticDeepLinks` is off or no `onLink` is set. It returns `null` the second time, and always `null` while the automatic path delivers the launch link.
- **At most once.** A delivered link is never offered again. A process death or an engine disposal while a tap's final step is in flight can lose that one delivery, and so can an `onLink` that throws before it navigates. If the process dies after the server recorded the click and before the app received the answer, the relaunch is a new launch and the click can be counted a second time.
- **iOS supersede is navigation only.** The older request still completes and can still be counted. On Android, a newer tap cancels the older request.
- **Another plugin can hide a cold-start link on iOS.** See [Another plugin handles links first](troubleshooting.md#7-another-plugin-handles-links-first-ios).

The channel between Dart and the native SDKs is described in [Channel contract](channel-contract.md).

## Related Guides

- [Integration Guide](integration-guide.md)
- [Error Handling](error-handling.md)
- [Attribution](attribution.md)
- [Deferred Deep Links](deferred-deep-links.md)
