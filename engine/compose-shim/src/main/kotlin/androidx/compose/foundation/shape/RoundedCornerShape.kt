package androidx.compose.foundation.shape

import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.Dp

class RoundedCornerShape internal constructor(internal val kind: String) : Shape

fun RoundedCornerShape(size: Dp): RoundedCornerShape = RoundedCornerShape("rounded")

fun RoundedCornerShape(percent: Int): RoundedCornerShape = RoundedCornerShape("rounded")

fun RoundedCornerShape(topStart: Dp = Dp(0f), topEnd: Dp = Dp(0f), bottomEnd: Dp = Dp(0f), bottomStart: Dp = Dp(0f)): RoundedCornerShape =
    RoundedCornerShape("rounded")

val CircleShape: RoundedCornerShape = RoundedCornerShape("circle")
