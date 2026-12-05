package androidx.compose.material3

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp

/** Material's type scale: the titles and headlines read as headings. */
class Typography(
    val displayLarge: TextStyle = TextStyle.heading(57.sp, FontWeight.Normal),
    val displayMedium: TextStyle = TextStyle.heading(45.sp, FontWeight.Normal),
    val displaySmall: TextStyle = TextStyle.heading(36.sp, FontWeight.Normal),
    val headlineLarge: TextStyle = TextStyle.heading(32.sp, FontWeight.Normal),
    val headlineMedium: TextStyle = TextStyle.heading(28.sp, FontWeight.Normal),
    val headlineSmall: TextStyle = TextStyle.heading(24.sp, FontWeight.Normal),
    val titleLarge: TextStyle = TextStyle.heading(22.sp, FontWeight.Normal),
    val titleMedium: TextStyle = TextStyle.heading(16.sp, FontWeight.Medium),
    val titleSmall: TextStyle = TextStyle(14.sp, FontWeight.Medium),
    val bodyLarge: TextStyle = TextStyle(16.sp, FontWeight.Normal),
    val bodyMedium: TextStyle = TextStyle(14.sp, FontWeight.Normal),
    val bodySmall: TextStyle = TextStyle(12.sp, FontWeight.Normal),
    val labelLarge: TextStyle = TextStyle(14.sp, FontWeight.Medium),
    val labelMedium: TextStyle = TextStyle(12.sp, FontWeight.Medium),
    val labelSmall: TextStyle = TextStyle(11.sp, FontWeight.Medium),
)

class Shapes

internal val LocalTypography = staticCompositionLocalOf { Typography() }
internal val LocalColorScheme = staticCompositionLocalOf { darkColorScheme() }
internal val LocalShapes = staticCompositionLocalOf { Shapes() }

object MaterialTheme {
    val typography: Typography
        @Composable @ReadOnlyComposable get() = LocalTypography.current

    val colorScheme: ColorScheme
        @Composable @ReadOnlyComposable get() = LocalColorScheme.current

    val shapes: Shapes
        @Composable @ReadOnlyComposable get() = LocalShapes.current
}

