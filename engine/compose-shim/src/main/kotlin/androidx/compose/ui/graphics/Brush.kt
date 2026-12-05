package androidx.compose.ui.graphics

import androidx.compose.ui.geometry.Offset

abstract class Brush {
    companion object {
        fun linearGradient(
            colors: List<Color>,
            start: Offset = Offset.Zero,
            end: Offset = Offset.Infinite,
            tileMode: TileMode = TileMode.Clamp,
        ): Brush = Gradient

        fun verticalGradient(colors: List<Color>): Brush = Gradient
        fun horizontalGradient(colors: List<Color>): Brush = Gradient
    }
}

private object Gradient : Brush()

class SolidColor(val value: Color) : Brush()
