package androidx.compose.ui.draw

import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Shape
import dev.akash.cs3engine.compose.DrawingElement

fun Modifier.clip(shape: Shape): Modifier = this.then(DrawingElement("clip"))
