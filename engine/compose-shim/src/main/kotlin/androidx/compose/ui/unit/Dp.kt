package androidx.compose.ui.unit

@JvmInline
value class Dp(val value: Float) {
    companion object {
        val Hairline = Dp(0f)
        val Infinity = Dp(Float.POSITIVE_INFINITY)
        val Unspecified = Dp(Float.NaN)
    }
}

val Int.dp: Dp get() = Dp(this.toFloat())
val Float.dp: Dp get() = Dp(this)
val Double.dp: Dp get() = Dp(this.toFloat())
