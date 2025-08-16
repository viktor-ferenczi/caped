extends Node
class_name Evaluation

# The input grid of rules have the Grid.Match flags on the matching cells
var input: Grid = null
var output: Grid = null

# Copy of the permutation stack at the time of evaluation
var actual_permutation_stack: Array[Permutation] = []

# The rule actually applied (used only for Rule nodes)
var actual_rule: Rule = null
