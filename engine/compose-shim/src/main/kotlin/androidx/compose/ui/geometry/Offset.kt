package androidx.compose.ui.geometry

@JvmInline
value class Offset internal constructor(@Suppress("unused") private val packedValue: Long) {
    companion object {
        val Zero = Offset(0L)
        val Infinite = Offset(0x7f8000007f800000L)
        val Unspecified = Offset(0x7fc000007fc00000L)
    }
}
