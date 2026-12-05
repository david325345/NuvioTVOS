package androidx.compose.ui.graphics

import android.graphics.Bitmap

private class BitmapImage(val bitmap: Bitmap) : ImageBitmap {
    override val width: Int get() = bitmap.width
    override val height: Int get() = bitmap.height
}

/** An Android bitmap as Compose's picture (an extension's QR code, a logo). */
fun Bitmap.asImageBitmap(): ImageBitmap = BitmapImage(this)

fun ImageBitmap.asAndroidBitmap(): Bitmap =
    (this as? BitmapImage)?.bitmap ?: throw UnsupportedOperationException("not an Android bitmap")
