package androidx.compose.foundation.layout

import androidx.compose.runtime.Applier
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ComposeNode
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.MeasurePolicy
import dev.akash.cs3engine.compose.LayoutNode
import dev.akash.cs3engine.compose.Policy

interface BoxScope {
    fun Modifier.align(alignment: Alignment): Modifier
    fun Modifier.matchParentSize(): Modifier
}

object BoxScopeInstance : BoxScope {
    override fun Modifier.align(alignment: Alignment): Modifier = this
    override fun Modifier.matchParentSize(): Modifier = this
}

/** What the inlined Box of an extension's code lays its node out with: a group. */
fun maybeCachedBoxMeasurePolicy(alignment: Alignment, propagateMinConstraints: Boolean): MeasurePolicy = Policy.Box

/** A box with nothing in it (a divider, a swatch): shown only when it's clickable. */
@Composable
fun Box(modifier: Modifier) {
    ComposeNode<LayoutNode, Applier<Any>>(
        factory = { LayoutNode().also { it.policy = Policy.Box } },
        update = { set(modifier) { this.modifier = it } },
    )
}
