package androidx.compose.ui.graphics

/** A colour, as Compose packs one (sRGB in the upper 32 bits). The views have none; only the values pass. */
@JvmInline
value class Color(val value: ULong) {
    val alpha: Float get() = ((value shr 56) and 0xffUL).toFloat() / 255f
    val red: Float get() = ((value shr 48) and 0xffUL).toFloat() / 255f
    val green: Float get() = ((value shr 40) and 0xffUL).toFloat() / 255f
    val blue: Float get() = ((value shr 32) and 0xffUL).toFloat() / 255f

    fun copy(
        alpha: Float = this.alpha,
        red: Float = this.red,
        green: Float = this.green,
        blue: Float = this.blue,
    ): Color = Color(red, green, blue, alpha)

    companion object {
        val Black = Color(0xFF000000)
        val DarkGray = Color(0xFF444444)
        val Gray = Color(0xFF888888)
        val LightGray = Color(0xFFCCCCCC)
        val White = Color(0xFFFFFFFF)
        val Red = Color(0xFFFF0000)
        val Green = Color(0xFF00FF00)
        val Blue = Color(0xFF0000FF)
        val Yellow = Color(0xFFFFFF00)
        val Cyan = Color(0xFF00FFFF)
        val Magenta = Color(0xFFFF00FF)
        val Transparent = Color(0x00000000)
        val Unspecified = Color(0UL)
    }
}

fun Color(color: Long): Color = Color((color.toULong() and 0xffffffffUL) shl 32)

fun Color(color: Int): Color = Color(color.toLong() and 0xffffffffL)

fun Color(red: Float, green: Float, blue: Float, alpha: Float = 1f): Color {
    fun channel(value: Float) = (value.coerceIn(0f, 1f) * 255f + 0.5f).toInt().toLong()
    return Color((channel(alpha) shl 24) or (channel(red) shl 16) or (channel(green) shl 8) or channel(blue))
}
