package androidx.compose.ui.graphics.vector

import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.unit.Dp

/** A vector picture: the views show none, only its name. */
class ImageVector internal constructor(val name: String) {
    class Builder(
        private val name: String = "",
        private val defaultWidth: Dp,
        private val defaultHeight: Dp,
        private val viewportWidth: Float,
        private val viewportHeight: Float,
        private val tintColor: Color = Color.Unspecified,
        private val tintBlendMode: BlendMode = BlendMode.SrcIn,
        private val autoMirror: Boolean = false,
    ) {
        fun addPath(
            pathData: List<PathNode>,
            pathFillType: PathFillType = PathFillType.NonZero,
            name: String = "",
            fill: Brush? = null,
            fillAlpha: Float = 1.0f,
            stroke: Brush? = null,
            strokeAlpha: Float = 1.0f,
            strokeLineWidth: Float = 0.0f,
            strokeLineCap: StrokeCap = StrokeCap.Butt,
            strokeLineJoin: StrokeJoin = StrokeJoin.Miter,
            strokeLineMiter: Float = 4.0f,
            trimPathStart: Float = 0.0f,
            trimPathEnd: Float = 1.0f,
            trimPathOffset: Float = 0.0f,
        ): Builder = this

        fun build(): ImageVector = ImageVector(name)
    }
}

abstract class PathNode

class PathParser {
    fun parsePathString(pathData: String): PathParser = this
    fun toNodes(): List<PathNode> = emptyList()
}
