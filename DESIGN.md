# Search: design decisions

What was decided, where it comes from, why it fits FrandsenTV and what was left out.
"HIG" is Apple's [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines),
read in December 2026. Only the ideas are used: icons, fonts and artwork are FrandsenTV's own.

## Searching

### Search starts while you type
- **Decision:** a search is sent 300 ms after the last change. Enter sends it at once.
- **Source:** HIG, [Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields): "If possible, start search immediately when a person types."
- **Why here:** typing with a remote is slow, so three letters should already give something to pick.
- **Not done:** no request per letter. The 300 ms is my own judgement: long enough to skip the letters in a fast word, short enough not to feel like a wait.

### An older answer may fill the screen, but never replace a newer one
- **Decision:** while "batman" is on its way, the answer for "bat" is shown if nothing newer is. After that, only higher request numbers get in. Numbers sent before a filter change, a clear or a close are ignored.
- **Source:** the project brief. Showing the intermediate answer follows HIG, [Loading](https://developer.apple.com/design/human-interface-guidelines/loading): "Show something as soon as possible."
- **Why here:** the core answers in its own time and order.
- **Not done:** waiting for the latest answer only. It is simpler, but the page would stay empty for as long as you keep typing.

### The field says what it searches
- **Decision:** a magnifying glass, placeholder text and a clear button, at the top of the page.
- **Source:** HIG, Search fields: "Use placeholder text to help people know what they can search for", and [Searching](https://developer.apple.com/design/human-interface-guidelines/searching): "give it a primary position".
- **Why here:** it is the only thing on the page before you type.
- **Not done:** recent searches and suggestions, which the HIG recommends. The backend has no call for them, and the TV is shared: the HIG itself warns that people may not want their history shown to others.

### Filters are a visible row, starting at All
- **Decision:** All, Movies & TV, Movies, TV shows and People stand under the field. OK picks one and searches again at once. The placeholder text follows the filter.
- **Source:** HIG, Search fields: "Use a scope bar to filter among clearly defined search categories" and "Default to a broader scope and let people refine it as they need."
- **Why here:** five choices fit in one row, and the chips look like those on `PersonPage`: white pill for focus, white text with an amber underline for the one in use.
- **Not done:** switching as soon as a chip gets focus, like the tabs in the top bar. Walking from All to People would send three searches nobody asked for.

## Results

### All shows one sideways row per group, the other filters a grid
- **Decision:** under All, Movies & TV and People each get a titled row. A single filter fills the page with a grid.
- **Source:** HIG, Search fields: "consider categorizing them to help people find what they want". HIG, Layout: "use scrollable sections to showcase additional content, which is particularly useful for media-focused apps".
- **Why here:** both groups are on screen at once, and People is one press down however many movies match. It also reads like the rows on the home page.
- **Not done:** two grids under each other. With 30 movies, People would be five rows down.

### People are round, titles are posters
- **Decision:** people get a round photo with a ring for focus, as in `CastRow`, and initials when there is no photo.
- **Source:** existing FrandsenTV components. HIG, [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility): "Convey information with more than color alone."
- **Why here:** the shape alone tells the two kinds apart.
- **Not done:** reusing `CastRow` itself. It has a fixed "Cast & crew" heading and always fills its own row, so it can't be a grid.

### Posters with the title under them
- **Decision:** `MediaCard` as on the home page, plus title and year below. The text moves down when the focused poster grows.
- **Source:** HIG, [Layout](https://developer.apple.com/design/human-interface-guidelines/layout), tvOS: "Consider how elements look when they're focused, and make sure you don't let them overlap important information."
- **Why here:** the home page shows the title in its hero. Search has no hero, and many results look alike without a title.
- **Not done:** a hero for the focused result. It would take half the screen from the results.

### Sizes follow the window
- **Decision:** everything scales from a 1080p TV. The number of columns follows from the width, with at least two. The page keeps 96 × 60 px free at the edges at 1080p, less in small windows.
- **Source:** HIG, Layout: "Design a layout that adapts gracefully and consistently", and for tvOS 60 pt at the top and bottom and 80 pt at the sides.
- **Why here:** the same page runs full screen on the TV and in a small window while developing. 96 px is the margin `PersonPage` already uses.
- **Not done:** the card size from Settings (`Ui.cardScale`) is not used yet, because that module isn't in this repository.
