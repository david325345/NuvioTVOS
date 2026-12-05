package dev.akash.cs3engine.compose

import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.platform.ComposeView

/** The view a composition is in: a dialog it shows is attributed to that view's window. */
val LocalComposeView = staticCompositionLocalOf<ComposeView?> { null }
