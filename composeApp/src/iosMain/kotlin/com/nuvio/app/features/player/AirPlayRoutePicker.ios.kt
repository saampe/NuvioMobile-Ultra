package com.nuvio.app.features.player

import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.Modifier
import androidx.compose.ui.viewinterop.UIKitInteropInteractionMode
import androidx.compose.ui.viewinterop.UIKitInteropProperties
import androidx.compose.ui.viewinterop.UIKitView
import kotlinx.cinterop.ExperimentalForeignApi
import platform.UIKit.UIView

@OptIn(ExperimentalComposeUiApi::class, ExperimentalForeignApi::class)
@Composable
internal actual fun PlatformAirPlayRoutePicker(
    modifier: Modifier,
    onPresentingChanged: (Boolean) -> Unit,
) {
    if (!NuvioPlayerBridgeFactory.isRegistered) return

    val latestOnPresentingChanged = rememberUpdatedState(onPresentingChanged)
    UIKitView(
        factory = {
            val observer = NuvioAirPlayPickerObserver { presenting ->
                latestOnPresentingChanged.value(presenting)
            }
            NuvioPlayerBridgeFactory.createAirPlayRoutePicker(observer) ?: UIView()
        },
        onRelease = { latestOnPresentingChanged.value(false) },
        modifier = modifier,
        properties = UIKitInteropProperties(
            interactionMode = UIKitInteropInteractionMode.NonCooperative,
            isNativeAccessibilityEnabled = true,
        ),
    )
}
