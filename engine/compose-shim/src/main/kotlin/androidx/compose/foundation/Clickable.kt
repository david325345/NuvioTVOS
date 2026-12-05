package androidx.compose.foundation

import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import dev.akash.cs3engine.compose.ClickableElement

/** A click on whatever this modifier is on: its view takes it (UiTree shows it tappable). */
fun Modifier.clickable(
    enabled: Boolean = true,
    onClickLabel: String? = null,
    role: Role? = null,
    interactionSource: MutableInteractionSource? = null,
    onClick: () -> Unit,
): Modifier = this.then(ClickableElement(enabled, onClickLabel, onClick))

fun Modifier.clickable(
    enabled: Boolean = true,
    onClickLabel: String? = null,
    role: Role? = null,
    onClick: () -> Unit,
): Modifier = this.then(ClickableElement(enabled, onClickLabel, onClick))

fun Modifier.clickable(
    interactionSource: MutableInteractionSource?,
    indication: Any?,
    enabled: Boolean = true,
    onClickLabel: String? = null,
    role: Role? = null,
    onClick: () -> Unit,
): Modifier = this.then(ClickableElement(enabled, onClickLabel, onClick))
