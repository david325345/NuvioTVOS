package androidx.compose.ui

/**
 * Compose's Modifier, as the engine's Compose stand-in has it: a chain of elements the views read (a click,
 * a weight) or keep (the rest is drawing).
 */
interface Modifier {
    infix fun then(other: Modifier): Modifier = if (other === Modifier) this else CombinedModifier(this, other)

    fun <R> foldIn(initial: R, operation: (R, Element) -> R): R = initial
    fun <R> foldOut(initial: R, operation: (Element, R) -> R): R = initial
    fun any(predicate: (Element) -> Boolean): Boolean = false
    fun all(predicate: (Element) -> Boolean): Boolean = true

    interface Element : Modifier {
        override fun <R> foldIn(initial: R, operation: (R, Element) -> R): R = operation(initial, this)
        override fun <R> foldOut(initial: R, operation: (Element, R) -> R): R = operation(this, initial)
        override fun any(predicate: (Element) -> Boolean): Boolean = predicate(this)
        override fun all(predicate: (Element) -> Boolean): Boolean = predicate(this)
    }

    companion object : Modifier {
        override infix fun then(other: Modifier): Modifier = other
        override fun toString() = "Modifier"
    }
}

class CombinedModifier(val outer: Modifier, val inner: Modifier) : Modifier {
    override fun <R> foldIn(initial: R, operation: (R, Modifier.Element) -> R): R =
        inner.foldIn(outer.foldIn(initial, operation), operation)

    override fun <R> foldOut(initial: R, operation: (Modifier.Element, R) -> R): R =
        outer.foldOut(inner.foldOut(initial, operation), operation)

    override fun any(predicate: (Modifier.Element) -> Boolean): Boolean = outer.any(predicate) || inner.any(predicate)
    override fun all(predicate: (Modifier.Element) -> Boolean): Boolean = outer.all(predicate) && inner.all(predicate)
}
