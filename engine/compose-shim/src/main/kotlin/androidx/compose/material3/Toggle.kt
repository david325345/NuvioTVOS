package androidx.compose.material3

import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.runtime.Applier
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ComposeNode
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import dev.akash.cs3engine.compose.ToggleNode

@Composable
internal fun ShimToggle(
    kind: ToggleNode.Kind,
    checked: Boolean,
    onChange: ((Boolean) -> Unit)?,
    onClick: (() -> Unit)?,
    modifier: Modifier,
    enabled: Boolean,
) {
    ComposeNode<ToggleNode, Applier<Any>>(
        factory = { ToggleNode(kind) },
        update = {
            set(checked) { this.checked = it }
            set(onChange) { this.onChange = it }
            set(onClick) { this.onClick = it }
            set(enabled) { this.enabled = it }
            set(modifier) { this.modifier = it }
        },
    )
}

