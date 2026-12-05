package androidx.compose.ui.platform;

import android.content.Context;
import android.util.AttributeSet;
import android.view.View;
import android.widget.FrameLayout;
import androidx.compose.runtime.CompositionContext;
import dev.akash.cs3engine.compose.ViewComposition;
import kotlin.jvm.functions.Function2;
import kotlin.jvm.internal.DefaultConstructorMarker;

/**
 * Compose in a view, as an extension's dialog holds its screen: its content is composed at once into stand-in views,
 * children of this one, and again as its state changes. (In Java: the stand-ins' ViewGroup narrows View's overlay,
 * which a Kotlin subclass can't resolve.)
 */
public class ComposeView extends FrameLayout {
    private final ViewComposition composition;

    public ComposeView(Context context) {
        this(context, null, 0);
    }

    public ComposeView(Context context, AttributeSet attrs) {
        this(context, attrs, 0);
    }

    public ComposeView(Context context, AttributeSet attrs, int defStyleAttr) {
        super(context, attrs, defStyleAttr);
        composition = new ViewComposition(context, this);
        addOnAttachStateChangeListener(new View.OnAttachStateChangeListener() {
            @Override public void onViewAttachedToWindow(View v) {}
            @Override public void onViewDetachedFromWindow(View v) { disposeComposition(); }
        });
    }

    /** Kotlin's constructor with its defaults, which extensions built with Kotlin call. */
    public ComposeView(Context context, AttributeSet attrs, int defStyleAttr, int defaults, DefaultConstructorMarker marker) {
        this(context, (defaults & 2) != 0 ? null : attrs, (defaults & 4) != 0 ? 0 : defStyleAttr);
    }

    /** The composition this one's is part of (a dialog's, of the screen that shows it). */
    public void setParentCompositionContext(CompositionContext parent) {
        composition.setParent(parent);
    }

    /** Compositions end with their view's window here, whatever the strategy. */
    public void setViewCompositionStrategy(ViewCompositionStrategy strategy) {}

    @SuppressWarnings("unchecked")
    public void setContent(Function2 content) {
        composition.setContent(content);
    }

    public boolean getHasComposition() {
        return composition.getHasComposition();
    }

    public void disposeComposition() {
        composition.dispose();
    }

    public void createComposition() {}

    /** Its composition, for the engine's own Kotlin (a Compose dialog's window). */
    public ViewComposition getShimComposition() {
        return composition;
    }
}
