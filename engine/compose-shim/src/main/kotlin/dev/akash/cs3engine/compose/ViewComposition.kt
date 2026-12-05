package dev.akash.cs3engine.compose

import android.content.Context
import android.view.ViewGroup
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Composition
import androidx.compose.runtime.CompositionContext
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.LocalContext

/** A ComposeView's composition: composed at once (on the engine's main thread) into stand-in views under it. */
class ViewComposition(private val context: Context, private val view: ComposeView) {
    private val host = ShimHost(context, view)
    private var composition: Composition? = null
    var parent: CompositionContext? = null

    fun setContent(content: @Composable () -> Unit) {
        val composition = composition ?: Composition(ShimApplier(host), parent ?: ComposeHost.recomposer).also { composition = it }
        composition.setContent {
            CompositionLocalProvider(LocalContext provides context, LocalComposeView provides view) {
                content()
            }
        }
    }

    val hasComposition: Boolean get() = composition != null

    fun dispose() {
        composition?.dispose()
        composition = null
    }
}
