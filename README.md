# Word Golf

Word Golf is a puzzle game where you transform a Tee Word (Start) into a Hole Word (End) by changing a single letter at a time. Each swing must form a playable word.

## The Objective

Your goal is to build a chain of words connecting the start and the end.

1. **Start:** You are given a starting word and a target word.
2. **Swing:** Change exactly one letter to form a new valid word.
3. **Hole Out:** Continue until you reach the target word.

## Scoring

Unlike real golf, where you want a low score, in Word Golf you want a high score. Your score is determined by the difficulty of the puzzle (the Par) and how efficiently you solve it.

### What is Par?

Normal puzzles use the basic word list; Advanced puzzles use the advanced word list. The game calculates the shortest possible path between the two words. Par counts the intermediate words in this path, excluding the tee and hole. The final move into the hole is automatic.

**Example: HEAD → TAIL**

Shortest Path: `HEAD → HELD → HELL → TELL → TALL → TAIL`

Par: 4 (Four words are played between tee and hole)

### Normal Mode Scoring

In Normal Mode, puzzles are generated using common words, but you can use any valid Scrabble word (including obscure ones) to find shortcuts.

- **Match Par:** You get points equal to the Par.
- **Beat Par (Birdie/Eagle):** +1 point for every word under Par.
- **Over Par (Bogey):** -1 point for every extra word (minimum score: 1).

### Advanced Mode Scoring

In Advanced Mode, puzzles use the full Scrabble dictionary. Since the game already calculated the shortest path using all available words, it is impossible to beat Par.

- **Double Points:** Solving the puzzle awards 2× Par.
- **No Penalties:** No point deductions for going over Par.

*Note: You lose 1 point for each Hint used in either mode.*

### Difficulty Setting

The difficulty setting is a limit on how difficult a puzzle might be, but otherwise, the puzzles are generated randomly. It is possible for a puzzle in Unlimited Difficulty, in Advanced mode, to be easy to solve! But don't count on it.

## Saved Progress, Statistics, and Hints

Your current puzzle, moves, revealed hints, and unfinished input are saved automatically on this device. Completed results are saved too. Starting a new game or changing mode/difficulty replaces the current puzzle.

Statistics records puzzles solved, the percentage of solved puzzles completed at or below par, hint-free completions, and high scores separately for Normal and Advanced. An existing combined high score is preserved as an earlier overall record; older games cannot be assigned to either mode retroactively.

The hint buttons reveal a legal next step from your current word, using the full accepted dictionary and avoiding words already played. Play the revealed step before asking again. If there is no route without revisiting words, the game recommends Undo without charging a hint. The menu also offers the original route hint, which reveals a word from the par path. Both kinds share a limit of two hints and cost one point each, with a minimum final score of one.

After a puzzle ends, the results show your path and a shortest path using the full accepted dictionary. A win also shows the score before hints, the actual hint deduction, and the final score. Normal-mode par still uses the basic dictionary, so that shortest path may be shorter than par.

## Game Modes & Word Lists

### Normal Mode

- **The Puzzles:** Start and target words come from a hand-reviewed endpoint list; par paths use the ~1,300-word basic dictionary.
- **Your Dictionary:** You can input words from the full ~5,500 Scrabble word list.
- **Strategy:** Use your knowledge of obscure words to find shortcuts!

### Advanced Mode

- **The Puzzles:** Created using the full Scrabble dictionary (~5,500 words).
- **Your Dictionary:** Full Scrabble dictionary.
- **Strategy:** Survival. These puzzles can be tricky!

## Examples

### The "Beat the Par" Shortcut (Normal Mode)

**Puzzle: HEAD → TAIL (Par 4)**

The "Common" Path (Par):
```
HEAD → HELD → HELL → TELL → TALL → TAIL
```
Score: 4 Points

The "Shortcut" Path (1 Under Par):
```
HEAD → TEAD → TEAL → TEIL → TAIL
```
Score: 5 Points (4 Base + 1 Bonus)

### The Long Way Around

**Puzzle: COLD → WARM (Par 3)**

The Path:
```
COLD → COLE → CORE → WORE → WORM → WARM
```

## History of the Game

### Pale Fire

The name "Word Golf" comes from Vladimir Nabokov's 1962 novel *Pale Fire*. The narrator, Charles Kinbote, describes the game as a pastime of the poet John Shade:

> "Some of my records are: hate—love in three, lass—male in four, and live—dead in five (with 'lend' in the middle)."

### Lewis Carroll's Doublets

While inspired by Nabokov, the puzzle itself was invented by Lewis Carroll (Charles Dodgson) on Christmas Day, 1877. Originally called "Word-links," he devised it for Julia and Ethel Arnold.

Carroll published the first puzzles under the name "Doublets" in *Vanity Fair* magazine in 1879. The game became a sensation in Victorian England and has appeared under many names since, including Laddergrams, Paragrams, and Stepword.

For more on the history and mathematics of word ladders, visit [Wikipedia](https://en.wikipedia.org/wiki/Word_ladder).

## Credits & Acknowledgments

### Design Elements

The butterfly icon was inspired by Nabokov's invented species Vanessa incognita, which he sketched in a copy of Pale Fire inscribed to his wife Vera. Nabokov was a serious lepidopterist who discovered and named actual butterfly species during his lifetime.

The index card background evokes the kind of ruled index cards Nabokov famously used to write his novels, composing scenes out of order and rearranging them as needed.

### Typography

The user interface uses [ChicagoFLF](https://fontlibrary.org/en/font/chicagoflf), a public domain recreation of the classic Macintosh Chicago bitmap font designed by Susan Kare. Puzzle words use American Typewriter.

## Development

Open `WordGolf.xcodeproj` in Xcode and select `WordGolf-Mac` or `WordGolf-iOS`.
Choose a Mac or simulator destination and Run. The checked-in Xcode project is
the build definition; no project generator or build wrapper is required.
The Swift Testing suite requires Xcode 16 or later.

For unsigned command-line builds from the repository root:

```sh
xcodebuild -project WordGolf.xcodeproj -scheme WordGolf-Mac \
  -configuration Debug -derivedDataPath build/mac CODE_SIGNING_ALLOWED=NO build
xcodebuild -project WordGolf.xcodeproj -scheme WordGolf-iOS \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/ios CODE_SIGNING_ALLOWED=NO build
```

The apps are `build/mac/Build/Products/Debug/Word Golf.app` and
`build/ios/Build/Products/Debug-iphonesimulator/Word Golf.app`. Use Xcode to run
on a simulator or configure signing for a physical device.

Run the regression tests:

```sh
swift test --package-path Packages/WordGolfCore
python3 scripts/test_generate_neighbors.py
```

The word-list source files and generated neighbor maps live in
`Packages/WordGolfCore/Sources/WordGolfCore/Resources`. After changing a source
word list, regenerate both maps and run the tests. `endpoints_normal.txt` is a separate, hand-reviewed allowlist for Normal starts and targets; it does not restrict guesses or intermediate words. Endpoint-only edits do not require regenerating the maps:

```sh
swift scripts/generate_neighbors.swift
swift test --package-path Packages/WordGolfCore
```

## License

Copyright (C) 2024 John Bergmayer

This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for more details.

See [LICENSE](LICENSE) for the full license text.

Note: The ChicagoFLF font included with this application is in the public domain.
