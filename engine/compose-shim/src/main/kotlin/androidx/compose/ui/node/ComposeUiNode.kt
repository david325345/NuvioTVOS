package androidx.compose.ui.node

import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.MeasurePolicy
import dev.akash.cs3engine.compose.LayoutNode
import dev.akash.cs3engine.compose.ShimNode

/**
 * A layout node, as the inlined Row, Column and Box of an extension's code make and set it: a
 * [LayoutNode] of the stand-in, which only keeps its kind and modifier.
 */
interface ComposeUiNode {
    companion object {
        val Constructor: () -> ComposeUiNode = { LayoutNode() }
        val VirtualConstructor: () -> ComposeUiNode = { LayoutNode() }
        val SetMeasurePolicy: ComposeUiNode.(MeasurePolicy) -> Unit = { (this as? LayoutNode)?.policy = it }
        val SetModifier: ComposeUiNode.(Modifier) -> Unit = { (this as? ShimNode)?.modifier = it }
        val SetResolvedCompositionLocals: ComposeUiNode.(Any?) -> Unit = {}
        val SetCompositeKeyHash: ComposeUiNode.(Any?) -> Unit = {}
        val ApplyOnDeactivatedNodeAssertion: ComposeUiNode.() -> Unit = {}
    }
}
