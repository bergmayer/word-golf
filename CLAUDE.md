# Word Golf Project Memory

## HTML Landing Page (wordgolf.html)

When generating or updating the landing page:

1. **Filename:** `wordgolf.html`
2. **CMS metadata** at the very top (before DOCTYPE):
   ```
   Menu: No
   Link: /wordgolf
   Fullscreen: Yes
   ```
3. **Image:** Use `_word_golf_butterfly.png` as the icon
4. **No support email section** - only include Privacy Policy
5. **App Store link:** Update placeholder `id000000000` with actual app ID when published

## Keeping Help Text in Sync

When updating help/rules text, update all four locations:
- iOS: `WordGolfProject/WordGolf-iOS/ContentView_iOS.swift` (help popover)
- Mac: `WordGolfProject/WordGolf-Mac/ContentView.swift` (help view)
- README: `README.md`
- Web: `wordgolf.html`

## Par Calculation

Par = number of swings (intermediate words between tee and hole)
- Path with 5 words = Par 3 (5 - 2 = 3 swings)
- Display: `path.count - 2`

## CRITICAL: Puzzle Validity

**Invalid puzzles must NEVER occur.** Every consecutive pair of words in a puzzle path must differ by exactly one letter. This is the fundamental rule of the game.

- `GameModel.swift` includes `isValidPath()` validation that checks every transition
- All generated paths are validated before being accepted
- If BFS returns an invalid path, it is rejected and regenerated
- An assertion guards against invalid puzzles as a final safety check

If an invalid puzzle ever appears, it is a critical bug that must be fixed immediately.
