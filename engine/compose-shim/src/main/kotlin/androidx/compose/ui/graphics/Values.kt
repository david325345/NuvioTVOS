package androidx.compose.ui.graphics

@JvmInline
value class StrokeCap internal constructor(@Suppress("unused") private val value: Int) {
    companion object {
        val Butt = StrokeCap(0)
        val Round = StrokeCap(1)
        val Square = StrokeCap(2)
    }
}

@JvmInline
value class StrokeJoin internal constructor(@Suppress("unused") private val value: Int) {
    companion object {
        val Miter = StrokeJoin(0)
        val Round = StrokeJoin(1)
        val Bevel = StrokeJoin(2)
    }
}

@JvmInline
value class TileMode internal constructor(@Suppress("unused") private val value: Int) {
    companion object {
        val Clamp = TileMode(0)
        val Repeated = TileMode(1)
        val Mirror = TileMode(2)
        val Decal = TileMode(3)
    }
}

@JvmInline
value class BlendMode internal constructor(@Suppress("unused") private val value: Int) {
    companion object {
        val SrcIn = BlendMode(5)
        val SrcOver = BlendMode(3)
    }
}

@JvmInline
value class PathFillType internal constructor(@Suppress("unused") private val value: Int) {
    companion object {
        val NonZero = PathFillType(0)
        val EvenOdd = PathFillType(1)
    }
}
