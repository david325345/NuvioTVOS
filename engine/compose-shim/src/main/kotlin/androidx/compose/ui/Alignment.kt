package androidx.compose.ui

/** Where a child sits in its group: the views don't place anything, so only the names. */
interface Alignment {
    interface Horizontal
    interface Vertical

    companion object {
        val TopStart: Alignment = Place
        val TopCenter: Alignment = Place
        val TopEnd: Alignment = Place
        val CenterStart: Alignment = Place
        val Center: Alignment = Place
        val CenterEnd: Alignment = Place
        val BottomStart: Alignment = Place
        val BottomCenter: Alignment = Place
        val BottomEnd: Alignment = Place
        val Top: Vertical = VerticalPlace
        val CenterVertically: Vertical = VerticalPlace
        val Bottom: Vertical = VerticalPlace
        val Start: Horizontal = HorizontalPlace
        val CenterHorizontally: Horizontal = HorizontalPlace
        val End: Horizontal = HorizontalPlace
    }
}

private object Place : Alignment
private object VerticalPlace : Alignment.Vertical
private object HorizontalPlace : Alignment.Horizontal
