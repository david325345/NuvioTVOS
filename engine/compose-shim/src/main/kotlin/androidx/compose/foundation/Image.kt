package androidx.compose.foundation

import androidx.compose.runtime.Applier
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ComposeNode
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.layout.ContentScale
import dev.akash.cs3engine.compose.IconNode

/** A picture: shown, as an icon, by its description (one without describes nothing and isn't shown). */
@Composable
fun Image(
    bitmap: ImageBitmap,
    contentDescription: String?,
    modifier: Modifier = Modifier,
    alignment: Alignment = Alignment.Center,
    contentScale: ContentScale = ContentScale.Fit,
    alpha: Float = 1.0f,
    colorFilter: ColorFilter? = null,
    filterQuality: FilterQuality = FilterQuality.Low,
) {
    ComposeNode<IconNode, Applier<Any>>(
        factory = { IconNode() },
        update = {
            set(contentDescription) { this.description = it }
            set(modifier) { this.modifier = it }
        },
    )
}
