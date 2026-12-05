package androidx.compose.ui.layout

/** How a picture fills its room: nothing is drawn here. */
interface ContentScale {
    companion object {
        val Crop: ContentScale = Scale
        val Fit: ContentScale = Scale
        val FillHeight: ContentScale = Scale
        val FillWidth: ContentScale = Scale
        val Inside: ContentScale = Scale
        val None: FixedScale = FixedScale(1.0f)
        val FillBounds: ContentScale = Scale
    }
}

private object Scale : ContentScale

data class FixedScale(val value: Float) : ContentScale
