package androidx.compose.ui.focus

import androidx.compose.ui.Modifier
import dev.akash.cs3engine.compose.DrawingElement

interface FocusState {
    val isFocused: Boolean
    val hasFocus: Boolean
    val isCaptured: Boolean
}

/** The views have no focus of their own (the app moves it): nothing is reported. */
fun Modifier.onFocusChanged(onFocusChanged: (FocusState) -> Unit): Modifier = this.then(DrawingElement("onFocusChanged"))
