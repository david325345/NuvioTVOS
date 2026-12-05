package androidx.compose.foundation.layout

import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import dev.akash.cs3engine.compose.DrawingElement

interface PaddingValues

fun PaddingValues(all: Dp): PaddingValues = object : PaddingValues {}

fun PaddingValues(horizontal: Dp = Dp(0f), vertical: Dp = Dp(0f)): PaddingValues = object : PaddingValues {}

fun PaddingValues(start: Dp = Dp(0f), top: Dp = Dp(0f), end: Dp = Dp(0f), bottom: Dp = Dp(0f)): PaddingValues = object : PaddingValues {}

fun Modifier.padding(start: Dp = Dp(0f), top: Dp = Dp(0f), end: Dp = Dp(0f), bottom: Dp = Dp(0f)): Modifier =
    this.then(DrawingElement("padding"))

fun Modifier.padding(horizontal: Dp = Dp(0f), vertical: Dp = Dp(0f)): Modifier = this.then(DrawingElement("padding"))

fun Modifier.padding(all: Dp): Modifier = this.then(DrawingElement("padding"))

fun Modifier.padding(paddingValues: PaddingValues): Modifier = this.then(DrawingElement("padding"))
