package androidx.compose.animation

import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.RowScope
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier

/** How content comes and goes: nothing is animated here. */
abstract class EnterTransition internal constructor() {
    operator fun plus(enter: EnterTransition): EnterTransition = this

    companion object {
        val None: EnterTransition = object : EnterTransition() {}
    }
}

abstract class ExitTransition internal constructor() {
    operator fun plus(exit: ExitTransition): ExitTransition = this

    companion object {
        val None: ExitTransition = object : ExitTransition() {}
    }
}

interface AnimatedVisibilityScope

private object Scope : AnimatedVisibilityScope

/** [content] while [visible], at once. */
@Composable
fun AnimatedVisibility(
    visible: Boolean,
    modifier: Modifier = Modifier,
    enter: EnterTransition = EnterTransition.None,
    exit: ExitTransition = ExitTransition.None,
    label: String = "AnimatedVisibility",
    content: @Composable AnimatedVisibilityScope.() -> Unit,
) {
    if (visible) Scope.content()
}

@Composable
fun RowScope.AnimatedVisibility(
    visible: Boolean,
    modifier: Modifier = Modifier,
    enter: EnterTransition = EnterTransition.None,
    exit: ExitTransition = ExitTransition.None,
    label: String = "AnimatedVisibility",
    content: @Composable AnimatedVisibilityScope.() -> Unit,
) {
    if (visible) Scope.content()
}

@Composable
fun ColumnScope.AnimatedVisibility(
    visible: Boolean,
    modifier: Modifier = Modifier,
    enter: EnterTransition = EnterTransition.None,
    exit: ExitTransition = ExitTransition.None,
    label: String = "AnimatedVisibility",
    content: @Composable AnimatedVisibilityScope.() -> Unit,
) {
    if (visible) Scope.content()
}
