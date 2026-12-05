package androidx.compose.ui.text.input

@JvmInline
value class KeyboardType internal constructor(internal val value: Int) {
    companion object {
        val Unspecified = KeyboardType(0)
        val Text = KeyboardType(1)
        val Ascii = KeyboardType(2)
        val Number = KeyboardType(3)
        val Phone = KeyboardType(4)
        val Uri = KeyboardType(5)
        val Email = KeyboardType(6)
        val Password = KeyboardType(7)
        val NumberPassword = KeyboardType(8)
        val Decimal = KeyboardType(9)
    }
}

@JvmInline
value class ImeAction internal constructor(@Suppress("unused") private val value: Int) {
    companion object {
        val Unspecified = ImeAction(-1)
        val Default = ImeAction(1)
        val None = ImeAction(0)
        val Go = ImeAction(2)
        val Search = ImeAction(3)
        val Send = ImeAction(4)
        val Previous = ImeAction(5)
        val Next = ImeAction(6)
        val Done = ImeAction(7)
    }
}

@JvmInline
value class KeyboardCapitalization internal constructor(@Suppress("unused") private val value: Int) {
    companion object {
        val Unspecified = KeyboardCapitalization(-1)
        val None = KeyboardCapitalization(0)
        val Characters = KeyboardCapitalization(1)
        val Words = KeyboardCapitalization(2)
        val Sentences = KeyboardCapitalization(3)
    }
}

class PlatformImeOptions

/** How a field shows its text; a password's hides it (the stand-in's field is then a password field). */
interface VisualTransformation {
    companion object {
        val None: VisualTransformation = object : VisualTransformation {}
    }
}

class PasswordVisualTransformation(val mask: Char = '•') : VisualTransformation
