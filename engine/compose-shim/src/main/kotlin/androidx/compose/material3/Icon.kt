package androidx.compose.material3

import androidx.compose.runtime.Applier
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ComposeNode
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import dev.akash.cs3engine.compose.IconNode

/** An icon: shown by its description (one without describes nothing and isn't shown). */
@Composable
fun Icon(
    imageVector: ImageVector,
    contentDescription: String?,
    modifier: Modifier = Modifier,
    tint: Color = Color.Unspecified,
) {
    ComposeNode<IconNode, Applier<Any>>(
        factory = { IconNode() },
        update = {
            set(contentDescription) { this.description = it }
            set(modifier) { this.modifier = it }
        },
    )
}
