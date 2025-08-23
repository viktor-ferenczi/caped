## Complexity

Program complexity serves as a score on the leaderboard, lower is better.

### Calculating complexity

The complexity calculation attempts to approximate the number of bits needed to write down the (very large) number which could select the specific program from all other different programs of the same length.

The number of bits which would be required to encode the length of the program are ignored, because it is constant.

The complexity calculation does not depend on the evaluation of the program, only on its structure.

Complexity is calculated in `double` precision by adding up log2 of the number of all possible configurations for every rule and group of the program. The total complexity of the program is then rounded up to an integer. 

Node titles are free, since it is not used for CA evaluation.

Disabled nodes are free, since they are not evaluated.


#### Groups

The goal is to allow for the free structuring of the program into groups for human understanding without penalty, while still having a small cost of enabling repetition to reduce its excessive (and often redundant) use.

Enabling repetition costs 1 bit, while keeping it disabled is counted as a purely structural group, which is free.

Having no permutations is free. For permutations used the base complexity is 3.0 for the 3 bits signifying whether the color, marker and orientation permutations are in use.

Color and marker permutations are counted the same as inc ase of the rule neighborhood cells, based on the number of colors used in the rules.

The orientation costs `log2(8) = 3.0`

Please note, that the permutation target colors and markers are not counted as different ones, because they don't directly present in rule neighborhood or output cells.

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

It would be very complex to calculate it exactly, therefore we use a reasonable compression and approximation here. The goal is to prefer small neighborhoods, but large neighborhoods should also be usable if they are sparse. 

There are 16 possible neighborhood sizes, which is counted as 4 bits per rule, constant.

Each cell of the neighborhood is counted as one bit, constant. This is to account for the information whether they are used or not in the rule. This one bit is independent of the colors or markers used.

Each occupied cell counts as a fixed number of bits, which depends on the total number of different colors and markers used in the entire program. This accounts for the equivalence of choosing different colors or markers for the same purpose with equivalent output. 

It also encourages the reuse of the same marker for different phases of the program instead of changing it for no reason. It still allows humans to choose an intuitive marker in the first place.

In order to encourage the use of group permutations only the different colors and markers used directly in the program (before applying the permutations) are counted. This is required to avoid reducing the program's generality to different input colors by punishing color permutation. 

The use of "empty cell" or "no marker" in neighborhood cells is also counted as a different value. The "delete marker" output cell is counted the same as the "empty marker" in the neighborhood cells.

Each occupied neighborhood cell is then counted as:

`log2(color_count) + log2(marker_count)`

For example, if a program is using 2 colors and 4 markers, 
then each occupied neighborhood condition cell is counted as:

`log2(2) + log2(4) = 1 + 2 = 3` bits

#### Rule outputs

The output of the rule is counted as a single neighborhood cell.
