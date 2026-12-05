package androidx.compose.foundation.layout

import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import dev.akash.cs3engine.compose.DrawingElement

fun Modifier.width(width: Dp): Modifier = this.then(DrawingElement("width"))
fun Modifier.height(height: Dp): Modifier = this.then(DrawingElement("height"))
fun Modifier.size(size: Dp): Modifier = this.then(DrawingElement("size"))
fun Modifier.size(width: Dp, height: Dp): Modifier = this.then(DrawingElement("size"))
fun Modifier.widthIn(min: Dp = Dp.Unspecified, max: Dp = Dp.Unspecified): Modifier = this.then(DrawingElement("widthIn"))
fun Modifier.heightIn(min: Dp = Dp.Unspecified, max: Dp = Dp.Unspecified): Modifier = this.then(DrawingElement("heightIn"))
fun Modifier.fillMaxWidth(fraction: Float = 1f): Modifier = this.then(DrawingElement("fillMaxWidth"))
fun Modifier.fillMaxHeight(fraction: Float = 1f): Modifier = this.then(DrawingElement("fillMaxHeight"))
fun Modifier.fillMaxSize(fraction: Float = 1f): Modifier = this.then(DrawingElement("fillMaxSize"))
fun Modifier.wrapContentWidth(): Modifier = this
fun Modifier.wrapContentHeight(): Modifier = this
