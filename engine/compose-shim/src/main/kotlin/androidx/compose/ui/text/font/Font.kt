package androidx.compose.ui.text.font

class FontWeight(val weight: Int) {
    companion object {
        val Thin = FontWeight(100)
        val ExtraLight = FontWeight(200)
        val Light = FontWeight(300)
        val Normal = FontWeight(400)
        val Medium = FontWeight(500)
        val SemiBold = FontWeight(600)
        val Bold = FontWeight(700)
        val ExtraBold = FontWeight(800)
        val Black = FontWeight(900)
        val W400 = Normal
        val W500 = Medium
        val W600 = SemiBold
        val W700 = Bold
    }
}

@JvmInline
value class FontStyle(@Suppress("unused") private val value: Int) {
    companion object {
        val Normal = FontStyle(0)
        val Italic = FontStyle(1)
    }
}

abstract class FontFamily {
    companion object {
        val Default: SystemFontFamily = GenericFontFamily("default")
        val SansSerif: GenericFontFamily = GenericFontFamily("sans-serif")
        val Serif: GenericFontFamily = GenericFontFamily("serif")
        val Monospace: GenericFontFamily = GenericFontFamily("monospace")
        val Cursive: GenericFontFamily = GenericFontFamily("cursive")
    }
}

abstract class SystemFontFamily internal constructor() : FontFamily()

class GenericFontFamily internal constructor(val name: String) : SystemFontFamily()
