@file:JvmName("AndroidView_androidKt")

package androidx.compose.ui.viewinterop

import android.content.Context
import android.view.View
import androidx.compose.runtime.Applier
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ComposeNode
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import dev.akash.cs3engine.compose.ViewNode

private val NoOpUpdate: View.() -> Unit = {}

/** An extension's own view in its Compose screen, made once by [factory]. */
@Composable
fun <T : View> AndroidView(
    factory: (Context) -> T,
    modifier: Modifier = Modifier,
    update: (T) -> Unit = NoOpUpdate,
) {
    val context = LocalContext.current
    ComposeNode<ViewNode, Applier<Any>>(
        factory = { ViewNode(factory(context)) },
        update = {
            set(modifier) { this.modifier = it }
            set(update) {
                @Suppress("UNCHECKED_CAST")
                this.update = it as (View) -> Unit
            }
        },
    )
}
