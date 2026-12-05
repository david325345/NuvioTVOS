package dev.akash.cs3engine.compose

import android.app.Dialog
import android.content.Context
import android.view.KeyEvent
import android.view.View
import androidx.compose.runtime.Applier
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ComposeNode
import androidx.compose.runtime.CompositionContext
import androidx.compose.ui.platform.ComposeView
import dev.akash.cs3engine.stubs.Ui

/** A column and a row of the engine's own (a dialog's body and buttons). */
@Composable
fun ShimColumn(content: @Composable () -> Unit) {
    ComposeNode<LayoutNode, Applier<Any>>(factory = { LayoutNode().also { it.policy = Policy.Column } }, update = {}, content = content)
}

@Composable
fun ShimRow(content: @Composable () -> Unit) {
    ComposeNode<LayoutNode, Applier<Any>>(factory = { LayoutNode().also { it.policy = Policy.Row } }, update = {}, content = content)
}

/**
 * A Compose dialog's window: a stand-in dialog holding a ComposeView whose composition is part of the
 * screen's. It's attributed to the window of the view that shows it (the extension's own dialog), so the
 * engine takes it into that extension's screen.
 */
class ShimDialog(private val context: Context) {
    private val dialog = Dialog(context)
    private val view = ComposeView(context)
    private var closed = false

    fun open(parent: CompositionContext, owner: View?, onBack: () -> Unit, content: @Composable () -> Unit) {
        view.shimComposition.parent = parent
        view.shimComposition.setContent(content)
        dialog.setContentView(view)
        // Back is the screen's to answer (onDismissRequest), as on Android: the key listener takes it before the dialog
        // would cancel, and the window stays until the dialog leaves the composition.
        dialog.setOnKeyListener { _, keyCode, event ->
            if (keyCode != KeyEvent.KEYCODE_BACK) return@setOnKeyListener false
            if (event.action == KeyEvent.ACTION_UP) onBack()
            true
        }
        owner?.let { windowOf(it) }?.let { window -> Ui.own(dialog, window.fragment ?: window.owner) }
        dialog.show()
    }

    fun close() {
        if (closed) return
        closed = true
        if (dialog.isShowing) dialog.dismiss()
        view.disposeComposition()
    }

    private fun windowOf(view: View): Ui.Window? {
        var root: View = view
        while (true) root = (root.parent as? View) ?: break
        return Ui.windows().firstOrNull { it.root === root }
    }
}

/**
 * Calls [use] with the Back dispatcher of [view]'s window once it shows (a dialog with one: AppCompat's, a
 * component dialog): it shows after its content was first composed. Gives up after a few seconds. Returns a
 * call that stops waiting.
 */
fun onBackDispatcherOf(view: View, use: (androidx.activity.OnBackPressedDispatcher) -> Unit): () -> Unit {
    var stopped = false
    var tries = 0
    fun attempt() {
        if (stopped) return
        var root: View = view
        while (true) root = (root.parent as? View) ?: break
        val owner = Ui.windows().firstOrNull { it.root === root }?.owner
        if (owner is androidx.activity.OnBackPressedDispatcherOwner) {
            use(owner.onBackPressedDispatcher)
            return
        }
        if (++tries < 100) dev.akash.cs3engine.stubs.MainThread.postDelayed({ attempt() }, 50)
    }
    attempt()
    return { stopped = true }
}
