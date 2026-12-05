package androidx.compose.foundation.interaction

import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableSharedFlow

interface Interaction

/** Presses and focus of a control: the views report none. */
interface InteractionSource {
    val interactions: Flow<Interaction>
}

interface MutableInteractionSource : InteractionSource {
    suspend fun emit(interaction: Interaction)
    fun tryEmit(interaction: Interaction): Boolean
}

fun MutableInteractionSource(): MutableInteractionSource = object : MutableInteractionSource {
    override val interactions = MutableSharedFlow<Interaction>(extraBufferCapacity = 16)
    override suspend fun emit(interaction: Interaction) = interactions.emit(interaction)
    override fun tryEmit(interaction: Interaction): Boolean = interactions.tryEmit(interaction)
}
