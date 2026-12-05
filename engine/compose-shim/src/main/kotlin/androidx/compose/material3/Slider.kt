package androidx.compose.material3

import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.runtime.Applier
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ComposeNode
import androidx.compose.ui.Modifier
import dev.akash.cs3engine.compose.SliderNode

class SliderColors internal constructor()

@Composable
fun Slider(
    value: Float,
    onValueChange: (Float) -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    valueRange: ClosedFloatingPointRange<Float> = 0f..1f,
    steps: Int = 0,
    onValueChangeFinished: (() -> Unit)? = null,
    colors: SliderColors = SliderColors(),
    interactionSource: MutableInteractionSource? = null,
) {
    ComposeNode<SliderNode, Applier<Any>>(
        factory = { SliderNode() },
        update = {
            set(value) { this.value = it }
            set(valueRange) { this.range = it }
            set(steps) { this.steps = it }
            set(enabled) { this.enabled = it }
            set(onValueChange) { this.onValueChange = it }
            set(onValueChangeFinished) { this.onValueChangeFinished = it }
            set(modifier) { this.modifier = it }
        },
    )
}
