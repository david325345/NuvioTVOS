package androidx.compose.ui.text

import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.TextUnit

/**
 * A text style. The stand-in keeps what tells a heading: its size and weight, and whether Material's
 * typography calls it a title or headline.
 */
class TextStyle(
    val fontSize: TextUnit = TextUnit.Unspecified,
    val fontWeight: FontWeight? = null,
) {
    internal var heading: Boolean = false

    companion object {
        val Default = TextStyle()

        /** A style Material's typography gives to titles and headlines. */
        fun heading(fontSize: TextUnit, fontWeight: FontWeight?): TextStyle =
            TextStyle(fontSize, fontWeight).also { it.heading = true }

        /** Whether text in [style] (with [weight] over it) reads as a heading. */
        fun isHeading(style: TextStyle, weight: FontWeight?): Boolean =
            style.heading || ((weight ?: style.fontWeight)?.weight ?: 0) >= 700
    }
}

class TextLayoutResult internal constructor()
