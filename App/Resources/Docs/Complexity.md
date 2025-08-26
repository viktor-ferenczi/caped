## Complexity

Program complexity serves as a score on the leaderboard, lower is better.

### Calculating complexity

The complexity calculation attempts to approximate the number of bits needed to write down the (very large) number which could select the specific program from all the possible programs of the same length.

The number of bits which would be required to encode the length of the program are ignored, because it is constant.

The complexity calculation does not depend on the evaluation of the program, only on its structure.

Complexity is calculated in `double` precision by adding up the base 2 logarithm (number of "partial" bits) of the number of all possible configurations for every enabled rule and group of the program. The total complexity of the program is then rounded up to be integer. It is basically the length in bits with arithmetic encoding of the entire program with no further compression attempted. 

Node titles are free, since it is not used for CA evaluation.

Disabled nodes are free, since they are not evaluated.


#### Groups

The goal is to allow for the free structuring of the program into nested groups for human understanding without penalty, while still having a cost for enabling group level repetition to discourage its redundant use.

Enabling repetition costs `1` bit, while keeping it disabled is free.

Having no permutations is free. Each permutation cost the same as a rule cell (color and marker selection), plus `log2(8) = 3.0` for the orientation.

Permutations tend to have the same source color or marker, therefore they are not counted for each permutation, only the target color and marker. The cost of specifying the source color and marker is covered by the first identity permutation used to repeat the group as-is.

Please note, that the permutation target colors and markers are not counted as different ones. The reason for this is to allow for the use of permutations without having to pay for the additionally covered colors and markers which are present in the rule neighborhood or output cells. This promotes generality by the use of permutation.

#### Rules

The number of possible values for each rule option:   

- Invert: 2
- Single: 2
- Wrap: 2
- Keep/Pad/Crop: 3
- Repeat: 2

Product of the above: 48

The complexity cost of the options for each rule: `log2(48) ~= 5.584962500721156`

#### Rule conditions (neighborhoods)

There are 16 possible neighborhood sizes, which is counted as constant `log2(16) = 4.0` bits per rule.

Each cell in the neighborhood counts as the sum of the 2-based logarithm of the number of different colors and markers used in all the enabled rules, including the "empty" one. The cell cost is: `log2(color_count) + log2(marker_count)`

It encourages the reuse of colors and markers in non-interfering parts of the program to reduce the number of different ones. While it still allows for humans to choose an intuitive marker, since the calculation does not depend on the actual marker values.

In order to encourage the use of group permutations only the different colors and markers used directly in the program (before applying the permutations) are counted. This is required to avoid reducing the program's generality to different input colors by punishing color permutation. 

#### Rule outputs

The output of the rule is counted as a single neighborhood cell.
