package androidx.compose.foundation.layout

import androidx.compose.runtime.Applier
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ComposeNode
import androidx.compose.ui.Modifier
import dev.akash.cs3engine.compose.LayoutNode
import dev.akash.cs3engine.compose.Policy

/** Room between things: no view. */
@Composable
fun Spacer(modifier: Modifier) {
    ComposeNode<LayoutNode, Applier<Any>>(
        factory = { LayoutNode().also { it.policy = Policy.Spacer } },
        update = { set(modifier) { this.modifier = it } },
    )
}
