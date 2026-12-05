package androidx.compose.foundation.layout

import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.MeasurePolicy
import dev.akash.cs3engine.compose.Policy
import dev.akash.cs3engine.compose.WeightElement

interface ColumnScope {
    fun Modifier.weight(weight: Float, fill: Boolean = true): Modifier
    fun Modifier.align(alignment: Alignment.Horizontal): Modifier
}

object ColumnScopeInstance : ColumnScope {
    override fun Modifier.weight(weight: Float, fill: Boolean): Modifier = this.then(WeightElement(weight))
    override fun Modifier.align(alignment: Alignment.Horizontal): Modifier = this
}

/** What the inlined Column of an extension's code lays its node out with: a column. */
@Composable
fun columnMeasurePolicy(verticalArrangement: Arrangement.Vertical, horizontalAlignment: Alignment.Horizontal): MeasurePolicy = Policy.Column
