package androidx.activity.compose

import androidx.activity.OnBackPressedCallback
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import dev.akash.cs3engine.compose.LocalComposeView
import dev.akash.cs3engine.compose.onBackDispatcherOf

/**
 * Back for the screen while [enabled] (a settings screen going back a page): a callback of its window's Back
 * dispatcher, as Compose's own registers with the dialog it's in. The window shows after the screen is first
 * composed, so the callback is added once it has.
 */
@Composable
fun BackHandler(enabled: Boolean = true, onBack: () -> Unit) {
    val currentOnBack by rememberUpdatedState(onBack)
    val callback = remember {
        object : OnBackPressedCallback(enabled) {
            override fun handleOnBackPressed() = currentOnBack()
        }
    }
    SideEffect { callback.isEnabled = enabled }
    val view = LocalComposeView.current
    DisposableEffect(view, callback) {
        val cancel = view?.let { onBackDispatcherOf(it) { dispatcher -> dispatcher.addCallback(callback) } }
        onDispose {
            cancel?.invoke()
            callback.remove()
        }
    }
}
