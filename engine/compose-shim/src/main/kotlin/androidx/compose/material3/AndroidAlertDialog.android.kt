@file:JvmName("AndroidAlertDialog_androidKt")

package androidx.compose.material3

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCompositionContext
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.window.DialogProperties
import dev.akash.cs3engine.compose.LocalComposeView
import dev.akash.cs3engine.compose.ShimColumn
import dev.akash.cs3engine.compose.ShimDialog
import dev.akash.cs3engine.compose.ShimRow

/**
 * Material's alert dialog: a dialog window of the stand-in, its own composition part of this one's, so its
 * title, text and buttons follow the screen's state. Back asks [onDismissRequest], as on Android.
 */
@Composable
fun AlertDialog(
    onDismissRequest: () -> Unit,
    confirmButton: @Composable () -> Unit,
    modifier: Modifier = Modifier,
    dismissButton: @Composable (() -> Unit)? = null,
    icon: @Composable (() -> Unit)? = null,
    title: @Composable (() -> Unit)? = null,
    text: @Composable (() -> Unit)? = null,
    shape: Shape = RectangleShape,
    containerColor: Color = Color.Unspecified,
    iconContentColor: Color = Color.Unspecified,
    titleContentColor: Color = Color.Unspecified,
    textContentColor: Color = Color.Unspecified,
    tonalElevation: Dp = Dp(0f),
    properties: DialogProperties = DialogProperties(),
) {
    val typography = MaterialTheme.typography
    val body by rememberUpdatedState<@Composable () -> Unit> {
        ShimColumn {
            icon?.invoke()
            if (title != null) CompositionLocalProvider(LocalTextStyle provides typography.headlineSmall) { title() }
            if (text != null) CompositionLocalProvider(LocalTextStyle provides typography.bodyMedium) { text() }
            ShimRow {
                dismissButton?.invoke()
                confirmButton()
            }
        }
    }
    ShimDialogWindow(onDismissRequest, properties.dismissOnBackPress) { body() }
}

/** A dialog window holding [content], shown while this is in the composition. */
@Composable
internal fun ShimDialogWindow(onDismissRequest: () -> Unit, dismissOnBack: Boolean, content: @Composable () -> Unit) {
    val context = LocalContext.current
    val owner = LocalComposeView.current
    val parent = rememberCompositionContext()
    val dismiss by rememberUpdatedState(onDismissRequest)
    val currentContent by rememberUpdatedState(content)
    val window = remember { ShimDialog(context) }
    DisposableEffect(window) {
        window.open(parent, owner, onBack = { if (dismissOnBack) dismiss() }) { currentContent() }
        onDispose { window.close() }
    }
}
