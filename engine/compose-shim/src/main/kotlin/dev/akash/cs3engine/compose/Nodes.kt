package dev.akash.cs3engine.compose

import android.content.Context
import android.graphics.Typeface
import android.text.Editable
import android.text.InputType
import android.text.TextWatcher
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.CheckBox
import android.widget.CompoundButton
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.RadioButton
import android.widget.SeekBar
import android.widget.Switch
import android.widget.TextView
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.MeasurePolicy
import androidx.compose.ui.node.ComposeUiNode
import kotlin.math.roundToInt

/*
 * A Compose screen as the engine shows it: each node of the composition is backed by the Android stand-in views
 * the engine's screen reader (UiTree) and actions (UiActions) already know, so a screen written with Compose reads
 * and works as one written with views. Nothing is measured or drawn.
 */

/** A node of a Compose screen. Its views are made once and kept, so the screen's node ids stay as they were. */
abstract class ShimNode : ComposeUiNode {
    val children = mutableListOf<ShimNode>()
    var parent: ShimNode? = null
    var modifier: Modifier = Modifier

    /** The views this node puts in its parent, in order: none for a spacer, its children's for a pass-through. */
    internal abstract fun views(host: ShimHost): List<View>

    /** Its own and its descendants' words, as a button's or a field's label reads them. */
    internal open fun words(into: MutableList<String>) {
        children.forEach { it.words(into) }
    }

    /** The click of the nearest clickable node holding this one: a toggle with no callback of its own is its row's. */
    internal fun enclosingClick(): (() -> Unit)? {
        var node = parent
        while (node != null) {
            node.modifier.clickable()?.let { element -> return { if (element.enabled) element.onClick() } }
            node = node.parent
        }
        return null
    }
}

/** What the layouts measure by: here only which kind of group a node is. */
internal enum class Policy : MeasurePolicy { Row, Column, Box, Spacer }

/** Row, Column and Box, the extension's own (inlined) and the engine's: a group of its children's views. */
class LayoutNode : ShimNode() {
    var policy: MeasurePolicy? = null
    private var group: ViewGroup? = null
    private var groupPolicy: Any? = null

    override fun views(host: ShimHost): List<View> {
        if (policy === Policy.Spacer) return emptyList()
        val group = group(host)
        host.syncChildren(group, this)
        host.applyModifier(group, modifier)
        return if (group.childCount == 0 && !group.hasOnClickListeners()) emptyList() else listOf(group)
    }

    private fun group(host: ShimHost): ViewGroup {
        val kind = policy
        group?.let { if (groupPolicy === kind) return it }
        val made: ViewGroup = when (kind) {
            Policy.Row -> LinearLayout(host.context).apply { orientation = LinearLayout.HORIZONTAL }
            Policy.Column -> LinearLayout(host.context).apply { orientation = LinearLayout.VERTICAL }
            else -> FrameLayout(host.context)
        }
        group = made
        groupPolicy = kind
        return made
    }
}

/** Its children's views, as they are (the content of a slot, the screen's root). */
open class PassNode : ShimNode() {
    override fun views(host: ShimHost): List<View> = children.flatMap { it.views(host) }
}

/** A slot of a field (its label, placeholder): read for its words, not shown. */
class SlotNode(val name: String) : PassNode()

class TextNode : ShimNode() {
    var text: String = ""
    var heading = false
    private var view: TextView? = null

    override fun views(host: ShimHost): List<View> {
        if (text.isBlank()) return emptyList()
        val view = view ?: TextView(host.context).also { view = it }
        if (view.text?.toString() != text) view.text = text
        val bold = view.typeface?.isBold == true
        if (bold != heading) view.typeface = if (heading) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
        host.applyModifier(view, modifier)
        return listOf(view)
    }

    override fun words(into: MutableList<String>) {
        if (text.isNotBlank()) into += text
    }
}

/** Button, TextButton, OutlinedButton: its content's words on one button; an icon alone, an icon button. */
class ButtonNode : ShimNode() {
    var onClick: () -> Unit = {}
    var enabled = true
    private var button: Button? = null
    private var icon: ImageButton? = null

    override fun views(host: ShimHost): List<View> {
        val texts = mutableListOf<String>().also { list -> children.forEach { it.words(list) } }
        val label = texts.filter { it.isNotBlank() }.joinToString(" ")
        val view: TextView? = if (label.isNotEmpty() || iconLabel() == null) {
            button ?: Button(host.context).also { made ->
                button = made
                made.setOnClickListener { host.acted { onClick() } }
            }
        } else null
        if (view != null) {
            if (view.text?.toString() != label) view.text = label
            if (view.isEnabled != enabled) view.isEnabled = enabled
            return listOf(view)
        }
        val image = icon ?: ImageButton(host.context).also { made ->
            icon = made
            made.setOnClickListener { host.acted { onClick() } }
        }
        val description = iconLabel()
        if (image.contentDescription?.toString() != description) image.contentDescription = description
        if (image.isEnabled != enabled) image.isEnabled = enabled
        return listOf(image)
    }

    private fun iconLabel(): String? {
        fun find(node: ShimNode): String? {
            if (node is IconNode) return node.description?.takeIf { it.isNotBlank() }
            return node.children.firstNotNullOfOrNull(::find)
        }
        return children.firstNotNullOfOrNull(::find)
    }
}

/** Checkbox, Switch and RadioButton. */
class ToggleNode(private val kind: Kind) : ShimNode() {
    enum class Kind { Checkbox, Switch, Radio }

    var checked = false
    var enabled = true
    var onChange: ((Boolean) -> Unit)? = null
    var onClick: (() -> Unit)? = null
    private var view: CompoundButton? = null

    override fun views(host: ShimHost): List<View> {
        val view = view ?: when (kind) {
            Kind.Checkbox -> CheckBox(host.context)
            Kind.Switch -> Switch(host.context)
            Kind.Radio -> RadioButton(host.context)
        }.also { made ->
            view = made
            made.setOnCheckedChangeListener { _, isChecked ->
                if (host.syncing) return@setOnCheckedChangeListener
                host.acted {
                    when {
                        onChange != null -> onChange?.invoke(isChecked)
                        onClick != null -> onClick?.invoke()
                        // A toggle that only shows its row's state: the row's click.
                        else -> enclosingClick()?.invoke()
                    }
                }
            }
        }
        if (view.isChecked != checked) view.isChecked = checked
        if (view.isEnabled != enabled) view.isEnabled = enabled
        return listOf(view)
    }
}

/** OutlinedTextField: an EditText labelled by its label (or placeholder) slot. */
class FieldNode : ShimNode() {
    var value: String = ""
    var onValueChange: (String) -> Unit = {}
    var enabled = true
    var inputType = InputType.TYPE_CLASS_TEXT
    private var view: EditText? = null

    override fun views(host: ShimHost): List<View> {
        val view = view ?: EditText(host.context).also { made ->
            view = made
            made.addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {}
                override fun afterTextChanged(s: Editable?) {
                    if (host.syncing) return
                    val typed = s?.toString().orEmpty()
                    if (typed != value) host.acted { onValueChange(typed) }
                }
            })
        }
        if (view.text?.toString() != value) view.setText(value)
        val hint = slotWords("label") ?: slotWords("placeholder")
        if (view.hint?.toString() != hint) view.hint = hint
        if (view.inputType != inputType) view.inputType = inputType
        if (view.isEnabled != enabled) view.isEnabled = enabled
        return listOf(view)
    }

    private fun slotWords(name: String): String? {
        val slot = children.firstOrNull { it is SlotNode && it.name == name } ?: return null
        return mutableListOf<String>().also(slot::words).joinToString(" ").takeIf { it.isNotBlank() }
    }

    // A field's words are its value, not its label's: a button holding one doesn't read as it.
    override fun words(into: MutableList<String>) {}
}

/** Slider: a SeekBar over its range in its steps (100 of them when it has none). */
class SliderNode : ShimNode() {
    var value = 0f
    var range: ClosedFloatingPointRange<Float> = 0f..1f
    var steps = 0
    var enabled = true
    var onValueChange: (Float) -> Unit = {}
    var onValueChangeFinished: (() -> Unit)? = null
    private var view: SeekBar? = null

    private val divisions: Int get() = if (steps > 0) steps + 1 else 100

    override fun views(host: ShimHost): List<View> {
        val view = view ?: SeekBar(host.context).also { made ->
            view = made
            made.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(seekBar: SeekBar?, progress: Int, fromUser: Boolean) {
                    if (host.syncing || !fromUser) return
                    val span = range.endInclusive - range.start
                    host.acted { onValueChange(range.start + span * progress / divisions) }
                }

                override fun onStartTrackingTouch(seekBar: SeekBar?) {}
                override fun onStopTrackingTouch(seekBar: SeekBar?) {
                    if (!host.syncing) host.acted { onValueChangeFinished?.invoke() }
                }
            })
        }
        if (view.max != divisions) view.max = divisions
        val span = range.endInclusive - range.start
        val progress = if (span <= 0f) 0 else ((value - range.start) / span * divisions).roundToInt().coerceIn(0, divisions)
        if (view.progress != progress) view.progress = progress
        if (view.isEnabled != enabled) view.isEnabled = enabled
        return listOf(view)
    }
}

/** Icon: a picture with its description; one without describes nothing and isn't shown. */
class IconNode : ShimNode() {
    var description: String? = null
    private var view: ImageView? = null

    override fun views(host: ShimHost): List<View> {
        val description = description?.takeIf { it.isNotBlank() } ?: return emptyList()
        val view = view ?: ImageView(host.context).also { view = it }
        if (view.contentDescription?.toString() != description) view.contentDescription = description
        host.applyModifier(view, modifier)
        return listOf(view)
    }
}

/** AndroidView: the extension's own view, as it made it. */
class ViewNode(val view: View) : ShimNode() {
    var update: (View) -> Unit = {}

    override fun views(host: ShimHost): List<View> {
        update(view)
        return listOf(view)
    }
}
