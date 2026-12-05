package androidx.compose.ui

import androidx.compose.runtime.Composer

/** A layout's modifier as it stands: the stand-in's modifiers have nothing to compose. */
fun Composer.materializeModifier(modifier: Modifier): Modifier = modifier
