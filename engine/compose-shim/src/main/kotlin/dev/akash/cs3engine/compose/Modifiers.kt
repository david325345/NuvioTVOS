package dev.akash.cs3engine.compose

import androidx.compose.ui.CombinedModifier
import androidx.compose.ui.Modifier

/** A click: Modifier.clickable's, and a button's. */
class ClickableElement(val enabled: Boolean, val label: String?, val onClick: () -> Unit) : Modifier.Element

/** A row's or column's share of the room: RowScope's and ColumnScope's weight. */
class WeightElement(val weight: Float) : Modifier.Element

/** Everything the screen draws or measures by (padding, size, background, scroll): kept, but nothing reads it. */
class DrawingElement(val name: String) : Modifier.Element

/** The modifier's elements, outermost first. */
fun Modifier.elements(): List<Modifier.Element> {
    val out = ArrayList<Modifier.Element>()
    fun walk(modifier: Modifier) {
        when (modifier) {
            is CombinedModifier -> {
                walk(modifier.outer)
                walk(modifier.inner)
            }
            is Modifier.Element -> out += modifier
        }
    }
    walk(this)
    return out
}

/** The outermost click, as Compose's own: an inner one sits under it. */
fun Modifier.clickable(): ClickableElement? = elements().firstOrNull { it is ClickableElement } as ClickableElement?

fun Modifier.weight(): Float? = (elements().lastOrNull { it is WeightElement } as WeightElement?)?.weight
