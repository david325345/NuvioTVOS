package androidx.compose.foundation

import androidx.compose.foundation.gestures.FlingBehavior
import androidx.compose.foundation.interaction.InteractionSource
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import dev.akash.cs3engine.compose.DrawingElement

/** A scroll position: the app scrolls the screen itself, so it stays where the extension puts it. */
class ScrollState(initial: Int) {
    var value: Int = initial
        private set
    val maxValue: Int get() = Int.MAX_VALUE
    val interactionSource: InteractionSource = MutableInteractionSource()

    suspend fun scrollTo(value: Int): Float {
        val moved = value - this.value
        this.value = value
        return moved.toFloat()
    }

    suspend fun animateScrollTo(value: Int) {
        this.value = value
    }
}

@Composable
fun rememberScrollState(initial: Int = 0): ScrollState = remember { ScrollState(initial) }

fun Modifier.verticalScroll(
    state: ScrollState,
    enabled: Boolean = true,
    flingBehavior: FlingBehavior? = null,
    reverseScrolling: Boolean = false,
): Modifier = this.then(DrawingElement("verticalScroll"))

fun Modifier.horizontalScroll(
    state: ScrollState,
    enabled: Boolean = true,
    flingBehavior: FlingBehavior? = null,
    reverseScrolling: Boolean = false,
): Modifier = this.then(DrawingElement("horizontalScroll"))
