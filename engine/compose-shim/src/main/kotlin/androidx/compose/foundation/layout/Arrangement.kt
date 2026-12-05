package androidx.compose.foundation.layout

import androidx.compose.ui.unit.Dp

/** How a row or column spaces its children: the views don't place them, so only the names. */
object Arrangement {
    interface Horizontal
    interface Vertical
    interface HorizontalOrVertical : Horizontal, Vertical

    private object Spacing : HorizontalOrVertical

    val Start: Horizontal = Spacing
    val End: Horizontal = Spacing
    val Top: Vertical = Spacing
    val Bottom: Vertical = Spacing
    val Center: HorizontalOrVertical = Spacing
    val SpaceEvenly: HorizontalOrVertical = Spacing
    val SpaceBetween: HorizontalOrVertical = Spacing
    val SpaceAround: HorizontalOrVertical = Spacing

    fun spacedBy(space: Dp): HorizontalOrVertical = Spacing
}
