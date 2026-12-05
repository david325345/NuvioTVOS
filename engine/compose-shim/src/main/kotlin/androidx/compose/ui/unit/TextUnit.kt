package androidx.compose.ui.unit

/** A text size, in sp (the low 32 bits) with its kind in the high ones, as Compose packs it. */
@JvmInline
value class TextUnit internal constructor(internal val packedValue: Long) {
    val value: Float get() = Float.fromBits((packedValue and 0xffffffffL).toInt())
    val isSp: Boolean get() = (packedValue ushr 32) == 1L

    companion object {
        val Unspecified = TextUnit(0L)
    }
}

internal fun sp(value: Float) = TextUnit((1L shl 32) or (value.toRawBits().toLong() and 0xffffffffL))

val Int.sp: TextUnit get() = sp(this.toFloat())
val Float.sp: TextUnit get() = sp(this)
val Double.sp: TextUnit get() = sp(this.toFloat())
