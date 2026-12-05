package androidx.compose.material3

import android.text.InputType
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Applier
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ComposeNode
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import dev.akash.cs3engine.compose.FieldNode
import dev.akash.cs3engine.compose.SlotNode

class TextFieldColors internal constructor()

/** The stand-in field's input type: a password (by its transformation or keyboard), email, number or text. */
internal fun inputType(visualTransformation: VisualTransformation, keyboardOptions: KeyboardOptions, singleLine: Boolean): Int {
    val keyboard = keyboardOptions.keyboardType
    return when {
        visualTransformation is PasswordVisualTransformation || keyboard == KeyboardType.Password ->
            InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_PASSWORD
        keyboard == KeyboardType.NumberPassword -> InputType.TYPE_CLASS_NUMBER or 0x10
        keyboard == KeyboardType.Email -> InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS
        keyboard == KeyboardType.Number || keyboard == KeyboardType.Decimal || keyboard == KeyboardType.Phone -> InputType.TYPE_CLASS_NUMBER
        keyboard == KeyboardType.Uri -> InputType.TYPE_CLASS_TEXT or 0x10
        !singleLine -> InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_MULTI_LINE
        else -> InputType.TYPE_CLASS_TEXT
    }
}

/** A field, labelled by its label slot (or its placeholder's words). */
@Composable
internal fun ShimField(
    value: String,
    onValueChange: (String) -> Unit,
    modifier: Modifier,
    enabled: Boolean,
    label: @Composable (() -> Unit)?,
    placeholder: @Composable (() -> Unit)?,
    inputType: Int,
) {
    ComposeNode<FieldNode, Applier<Any>>(
        factory = { FieldNode() },
        update = {
            set(value) { this.value = it }
            set(onValueChange) { this.onValueChange = it }
            set(enabled) { this.enabled = it }
            set(inputType) { this.inputType = it }
            set(modifier) { this.modifier = it }
        },
        content = {
            if (label != null) Slot("label", label)
            if (placeholder != null) Slot("placeholder", placeholder)
        },
    )
}

@Composable
private fun Slot(name: String, content: @Composable () -> Unit) {
    ComposeNode<SlotNode, Applier<Any>>(factory = { SlotNode(name) }, update = {}, content = content)
}

@Composable
fun OutlinedTextField(
    value: String,
    onValueChange: (String) -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    readOnly: Boolean = false,
    textStyle: TextStyle = LocalTextStyle.current,
    label: @Composable (() -> Unit)? = null,
    placeholder: @Composable (() -> Unit)? = null,
    leadingIcon: @Composable (() -> Unit)? = null,
    trailingIcon: @Composable (() -> Unit)? = null,
    prefix: @Composable (() -> Unit)? = null,
    suffix: @Composable (() -> Unit)? = null,
    supportingText: @Composable (() -> Unit)? = null,
    isError: Boolean = false,
    visualTransformation: VisualTransformation = VisualTransformation.None,
    keyboardOptions: KeyboardOptions = KeyboardOptions.Default,
    keyboardActions: KeyboardActions = KeyboardActions.Default,
    singleLine: Boolean = false,
    maxLines: Int = if (singleLine) 1 else Int.MAX_VALUE,
    minLines: Int = 1,
    interactionSource: MutableInteractionSource? = null,
    shape: Shape = RectangleShape,
    colors: TextFieldColors = TextFieldColors(),
) = ShimField(value, onValueChange, modifier, enabled && !readOnly, label, placeholder, inputType(visualTransformation, keyboardOptions, singleLine))

