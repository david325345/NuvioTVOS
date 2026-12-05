package androidx.compose.foundation

import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.Dp
import dev.akash.cs3engine.compose.DrawingElement

fun Modifier.border(border: BorderStroke, shape: Shape = RectangleShape): Modifier = this.then(DrawingElement("border"))

fun Modifier.border(width: Dp, color: Color, shape: Shape = RectangleShape): Modifier = this.then(DrawingElement("border"))

fun Modifier.border(width: Dp, brush: Brush, shape: Shape): Modifier = this.then(DrawingElement("border"))
