package android.graphics;

/**
 * Compiled against only (see build.gradle.kts): at run time the engine's Android stand-ins carry Android's own
 * Bitmap, written whole by framework-gen.
 */
public final class Bitmap {
    private Bitmap() {}

    public int getWidth() {
        throw new UnsupportedOperationException();
    }

    public int getHeight() {
        throw new UnsupportedOperationException();
    }
}
