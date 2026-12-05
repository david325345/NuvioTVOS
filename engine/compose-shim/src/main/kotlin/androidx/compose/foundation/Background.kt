package androidx.compose.foundation

import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.Shape
import dev.akash.cs3engine.compose.DrawingElement

fun Modifier.background(color: Color, shape: Shape = RectangleShape): Modifier = this.then(DrawingElement("background"))

fun Modifier.background(brush: Brush, shape: Shape = RectangleShape, alpha: Float = 1.0f): Modifier =
    this.then(DrawingElement("background"))
