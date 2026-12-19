# Try the examples

## Change an input

1. Press **Cmd+Shift+E** to open the Example Browser.
2. Select **Dataflow Basics** or **Programs**.
3. Select a project and click **Open**.
4. Click **Run** to see the sample result.
5. Select a constant on the canvas.
6. Edit **Value** in the inspector.
7. Use double quotes for text and square brackets for lists.
8. Click **Run** again.
9. Press **Cmd+Shift+S** to save a copy.

The inspector accepts JSON values. For example, `3` is a number and `"3"` is text.
The console shows lists in parentheses. The inspector uses brackets.

Select a helper method in the sidebar to inspect its graph.
Use the case arrows to see its other cases.
Select `main` again to run the complete program.

## Dataflow Basics

| Example | What the graph does | Try this change | Expected result |
| --- | --- | --- | --- |
| [Map a List](../examples/map_list.json) | The `listMap` annotation adds the same offset to each item. | Change `10` to `-1`. | `(0 1 2)` |
| [Filter a List](../examples/filter_list.json) | The `partition` annotation sends positive numbers to the first pin and the rest to the second. | Change the list to `[0, 2, -3]`. | `(2) (0 -3)` |
| [Reduce a List](../examples/reduce_list.json) | The `reduce` primitive calls `add` with the running total and each amount. | Change the initial total from `0` to `100`. | `113` |
| [Handle an Error](../examples/handle_error.json) | Division sends an error to the second pin when the divisor is zero. | Change the divisor to `3`. | `4` |
| [Call a Method by Name](../examples/method_reference.json) | The `method-ref` primitive turns a name into a value that `call` can use. | Change `"square"` to `"double"`. | `12` |

## Programs

### [HP-25](hp25.md)

Click **Run** to open the calculator. Press **3 ENTER 4 + 2 ×** to get `14.00`.
The [calculator guide](hp25.md) shows how to record, run, and trace a program.

### [Word Frequency](../examples/word_frequency.json)

The sample has eight words and four distinct words.
The `words` method converts the text to lowercase and replaces common punctuation with spaces.
The `tally` method updates a dictionary once per word.
The `report` method sorts the keys and maps `format-row` over the list.

Change the text to `"Wind, WIND rain."`.
The IDE shows `3, 2, ("rain = 1" "wind = 2")`.
Use English text for this example. The lowercase operation handles ASCII letters.

### [Expression Calculator](../examples/expression_calculator.json)

The sample expression `"2 + 3 * (8 - 2) / 2"` gives `11`.
The `tokenize` method separates numbers, operators, and parentheses.
The `sum`, `product`, and `atom` methods each return a value and the remaining tokens.
The parser accepts up to 64 tokens.

| Enter this expression | Expected result |
| --- | --- |
| `"2+3*4"` | `14` |
| `"(2+3)*4"` | `20` |
| `"-6 * (2 - 5) + 3.5"` | `21.5` |
| `"2 / (3 - 3)"` | `division by zero` |

Open the second case of `more-product` to see division.
Follow the execution wire from the comparison to the call to `atom`.
The parser reads the next operand only if the operator matches.

### [Bike Traffic Dashboard](../examples/bike_dashboard.json)

Enter seven daily counts in order from Monday to Sunday.
Use whole numbers from 0 to 9999.
The `statistics` method computes the total, the rounded daily average, and the peak.
The `chart` method maps `day` over the counts and labels.
The tallest bars appear in gold.

![The chart shows 1,680 rides, an average of 240, and a Thursday peak of 340.](bike-dashboard.png)

Try `[10, 0, 0, 5, 0, 0, 0]`.
The peak moves to Monday. The console reports a total of 15, an average of 2, and a peak of 10.
The Apple renderer uses Core Text for labels. Other platforms still draw rectangles in place of text.
