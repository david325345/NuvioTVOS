package androidx.compose.ui.graphics

/** A picture: the views show none, only its description. */
interface ImageBitmap {
    val width: Int
    val height: Int
}

/** How a picture is scaled when drawn: nothing is drawn here. */
@JvmInline
value class FilterQuality internal constructor(val value: Int) {
    companion object {
        val None = FilterQuality(0)
        val Low = FilterQuality(1)
        val Medium = FilterQuality(2)
        val High = FilterQuality(3)
    }
}

/** A tint over a picture: nothing is drawn here. */
open class ColorFilter internal constructor()
