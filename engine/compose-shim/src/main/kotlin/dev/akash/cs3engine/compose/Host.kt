package dev.akash.cs3engine.compose

import android.content.Context
import android.view.View
import android.view.ViewGroup
import android.widget.LinearLayout
import androidx.compose.runtime.AbstractApplier
import androidx.compose.runtime.BroadcastFrameClock
import androidx.compose.runtime.Recomposer
import androidx.compose.runtime.snapshots.Snapshot
import androidx.compose.ui.Modifier
import dev.akash.cs3engine.stubs.MainThread
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import java.util.concurrent.atomic.AtomicBoolean

/**
 * The views of one composition (a ComposeView's): kept in step with its nodes after each change the
 * composition applies, and after each action, which the composition may answer with no change at all (a
 * toggle whose state the extension kept) and the views then go back to what the nodes say.
 */
class ShimHost(val context: Context, private val group: ViewGroup) {
    val root = PassNode()

    /** While the views are set from the nodes: their listeners don't report it as the person's doing. */
    var syncing = false
        private set

    private var syncPosted = false

    fun sync() {
        if (syncing) return
        syncing = true
        try {
            syncChildren(group, root)
        } finally {
            syncing = false
        }
    }

    /** What the person did ([action]: a callback of the extension's), then the views again once it has recomposed. */
    fun acted(action: () -> Unit) {
        try {
            action()
        } finally {
            if (!syncPosted) {
                syncPosted = true
                MainThread.post {
                    syncPosted = false
                    sync()
                }
            }
        }
    }

    /** [group]'s children made [node]'s children's views, in order; the same views keep their place. */
    internal fun syncChildren(group: ViewGroup, node: ShimNode) {
        val wanted = ArrayList<Pair<View, ShimNode>>()
        for (child in node.children) child.views(this).forEach { wanted += it to child }
        var same = group.childCount == wanted.size
        if (same) {
            for (i in wanted.indices) if (group.getChildAt(i) !== wanted[i].first) {
                same = false
                break
            }
        }
        if (same) return
        group.removeAllViews()
        for ((view, owner) in wanted) {
            (view.parent as? ViewGroup)?.takeIf { it !== group }?.removeView(view)
            val weight = owner.modifier.weight()
            if (group is LinearLayout) {
                val horizontal = group.orientation == LinearLayout.HORIZONTAL
                val params = if (weight != null && weight > 0f) {
                    LinearLayout.LayoutParams(
                        if (horizontal) 0 else ViewGroup.LayoutParams.MATCH_PARENT,
                        if (horizontal) ViewGroup.LayoutParams.WRAP_CONTENT else 0,
                        weight,
                    )
                } else {
                    LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT)
                }
                group.addView(view, params)
            } else {
                group.addView(view)
            }
        }
    }

    /** A node's modifier on its view: a click (and whether it's enabled); the rest is drawing. */
    internal fun applyModifier(view: View, modifier: Modifier) {
        val click = modifier.clickable()
        if (click == null) {
            if (view.hasOnClickListeners()) view.setOnClickListener(null)
            return
        }
        view.setTag(CLICK_TAG, click)
        if (!view.hasOnClickListeners()) {
            view.setOnClickListener { v ->
                val current = v.getTag(CLICK_TAG) as? ClickableElement
                if (current != null && current.enabled) acted { current.onClick() }
            }
        }
        if (view.isEnabled != click.enabled) view.isEnabled = click.enabled
    }

    companion object {
        private const val CLICK_TAG = 0x7e0c0001
    }
}

/** Inserts the composition's nodes into the tree, and the views follow once it has applied its changes. */
class ShimApplier(private val host: ShimHost) : AbstractApplier<ShimNode>(host.root) {
    override fun insertTopDown(index: Int, instance: ShimNode) {}

    override fun insertBottomUp(index: Int, instance: ShimNode) {
        current.children.add(index, instance)
        instance.parent = current
    }

    override fun remove(index: Int, count: Int) {
        repeat(count) { current.children.removeAt(index).parent = null }
    }

    override fun move(from: Int, to: Int, count: Int) {
        current.children.move(from, to, count)
    }

    override fun onClear() {
        root.children.clear()
    }

    override fun onEndChanges() {
        host.sync()
    }
}

/**
 * Compose's clock and recomposer for every screen, on the engine's main thread: the composition's state
 * changes are applied there (as Android's global snapshot manager does), and frames come when something
 * waits for one.
 */
object ComposeHost {
    private val applyScheduled = AtomicBoolean(false)

    val clock: BroadcastFrameClock = BroadcastFrameClock {
        MainThread.post { ComposeHost.clock.sendFrame(System.nanoTime()) }
    }

    val recomposer: Recomposer by lazy {
        Snapshot.registerGlobalWriteObserver {
            if (applyScheduled.compareAndSet(false, true)) {
                MainThread.post {
                    applyScheduled.set(false)
                    Snapshot.sendApplyNotifications()
                }
            }
        }
        val context = Dispatchers.Main + clock
        Recomposer(context).also { recomposer ->
            CoroutineScope(context).launch(start = CoroutineStart.UNDISPATCHED) { recomposer.runRecomposeAndApplyChanges() }
        }
    }
}
