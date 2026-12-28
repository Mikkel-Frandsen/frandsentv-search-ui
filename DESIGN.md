# Search: design decisions

What was decided, where it comes from, why it fits FrandsenTV and what was left out.
"HIG" is Apple's [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines),
read in December 2026. Only the ideas are used: icons, fonts and artwork are FrandsenTV's own.

## Place in the app

### Search is a button left of Home
- **Decision:** a magnifying glass at the start of the top bar. OK opens the search page over the page you are on. Resting on the button does nothing.
- **Source:** HIG, [Searching](https://developer.apple.com/design/human-interface-guidelines/searching): "give it a primary position". The exact spot is my own judgement.
- **Why here:** from the first tab it is one press away, and it is reachable from every page. The tabs keep their order.
- **Not done:** a sixth tab. Tabs open after resting on them for 0.4 seconds, and passing Search on the way to Games would then open it.

### Search has its own page in Settings
- **Decision:** Settings > Visual > Search: size of the search field, size of the keyboard, results per row and title size, with the same live sketch as the other pages.
- **Source:** the existing Settings screen, where every page has its own tile.
- **Why here:** how much you want to see at once depends on the TV and how far away you sit.
- **Not done:** the 0.3 and 10 second limits as settings. Nobody should need to think about them.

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
- **Decision:** All, Movies & TV, Movies, TV shows and People stand under the field. OK picks one and it takes effect at once. The placeholder text follows the filter.
- **Source:** HIG, Search fields: "Use a scope bar to filter among clearly defined search categories" and "Default to a broader scope and let people refine it as they need."
- **Why here:** five choices fit in one row, and the chips look like those on `PersonPage`: white pill for focus, white text with an amber underline for the one in use.
- **Not done:** switching as soon as a chip gets focus, like the tabs in the top bar. Walking from All to People would send three searches nobody asked for.

### Changing the filter keeps what is already found
- **Decision:** going from All to Movies with the same text shows the movies All already found, and fetches the full list silently. A filter that has been answered for this text isn't asked again. New text starts over.
- **Source:** the project owner's idea after testing. It fits HIG, [Loading](https://developer.apple.com/design/human-interface-guidelines/loading): "Show something as soon as possible."
- **Why here:** the results are already there, so an empty page and a wait make no sense.
- **Not done:** showing Movies under All while All loads. The missing people and shows would then push everything around. If the silent request gets no answer in 10 seconds, a line above the results says so.

## Results

### All mixes titles and people, best match first
- **Decision:** every filter shows one grid, in the order the backend sends. Under All, people stand between the titles. Their cards are as tall as the posters, with the name in line with the titles, so the rows stay even.
- **Source:** the project owner's choice after testing. The brief first asked for two groups under All. HIG, Search fields, also suggests grouping ("consider categorizing them to help people find what they want").
- **Why here:** the backend already sorts by the most likely match, and groups hid that: "tom" put Tom Hanks below the movies. At 1080p, 12 results are in view.
- **Not done:** headings, or a sideways row per kind. The filters Movies & TV and People still show one kind at a time.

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
- **Not done:** using the card size of the home page (`Ui.cardScale`). Search has its own settings, because it shares the screen with a keyboard.

### A missing poster gets an icon
- **Decision:** a small strip of film on a grey card, also while a poster loads.
- **Source:** my own judgement. The brief asks for a placeholder.
- **Why here:** `MediaCard` shows the title in place of the poster, and here the title is already underneath.
- **Not done:** a "no image" text. It would be the most eye-catching thing in the row.

### Things move instead of jumping
- **Decision:** the filter pill and underline glide, the first results rise into place, posters fade in. All of it takes 0.12 to 0.26 seconds. If a new answer holds the same results, nothing on screen changes.
- **Source:** feedback after the first test on Arch, where the page felt a little stiff. The limits follow HIG, Accessibility: "Be cautious with fast-moving and blinking animations."
- **Why here:** on a TV you follow the focus with your eyes, and a jump makes you look for it.
- **Not done:** bounce or overshoot. Nothing else in FrandsenTV does that.

## Keys and focus

### Everything is reachable with arrows, OK and Back
- **Decision:** field and filters are on top, with the keyboard and the results side by side under them. Arrows go where they point, Tab walks all of it in order. Down goes to the nearest card in the next row and remembers the column.
- **Source:** HIG, [Focus and selection](https://developer.apple.com/design/human-interface-guidelines/focus-and-selection), tvOS: people rely on "pressing the arrow keys on an attached keyboard" to reach every element on screen.
- **Why here:** the remote has no other way to move.
- **Not done:** wrapping at the ends of a row. Holding Right would lose your place without telling you.

| Key | Does |
|---|---|
| Arrows, Tab, Shift+Tab | move |
| Enter / OK | on the keyboard: types. In the field: goes to the keyboard, or to the results if you typed with a real one |
| Esc / Back | in the filters or results: to the keyboard. There it deletes one letter at a time, and closes the search when the field is empty. In the field it clears all the text first |
| Ctrl+F | to the field, text selected |
| Letters | continue the search text from anywhere on the page |

Esc and Ctrl+F follow the standard meanings in HIG, [Keyboards](https://developer.apple.com/design/human-interface-guidelines/keyboards) ("Cancel the current action or process", find). Back deleting letters was liked in testing. Typing from anywhere is my own judgement.

### Back undoes one step at a time
- **Decision:** Back from a details page, a person, the loading screen or the player lands on the result you chose, with the search as you left it. From a title you opened on a person's page, it goes to that person first. Closing the search puts you on its button in the top bar, and Back from there goes to Home, as before.
- **Source:** how Back already works in FrandsenTV between a person and a details page.
- **Why here:** you often look at several results before you pick one.
- **Not done:** closing the search with one press from anywhere. Back deletes letters on the keyboard, so leaving takes a press per letter; holding Back is quicker, and stops when the field is empty.

### Focus looks like it does in the rest of FrandsenTV
- **Decision:** white ring on cards and the field, white pill on chips and buttons.
- **Source:** HIG, Focus and selection: "Be consistent with the platform", and "use a focus ring for a text or search field".
- **Why here:** FrandsenTV is the platform. Someone who knows the home page knows this page.
- **Not done:** Apple's parallax effect.

### Focus only moves by itself when its place disappears
- **Decision:** new results never take the focus from the field or the keyboard. If you are in the results when an answer comes, you stay on the same title if it is still there. After "Try again", the first result gets the focus.
- **Source:** HIG, Focus and selection: "Avoid changing focus without people's interaction", with an exception for an item that disappears.
- **Why here:** answers arrive while you are already moving around.
- **Not done:** jumping to the first result as soon as there is one. The next letter would then go wrong.

### The keyboard stands beside the results
- **Decision:** a small keyboard, a to z with æ, ø, å and digits, is always at the left. Results update beside it. It dims while you browse, but nothing moves.
- **Source:** picked from three sketches after testing, with Apple's tvOS search screen as the reference for the arrangement. HIG, [Virtual keyboards](https://developer.apple.com/design/human-interface-guidelines/virtual-keyboards): "keep important parts of your interface visible while the virtual keyboard is onscreen".
- **Why here:** you see two rows of results while typing, and stop as soon as the right one is there.
- **Moving:** Right from the last key in a row goes to the results next to it. Left from the first card returns to the key you left. Up from the top keys goes to the filters.
- **Not done:** folding it away while you browse, which would show 16 results but shift the posters every time. `OnScreenKeyboard` isn't used, because it is a popup over the whole window. `SideKeyboard.qml` borrows its colors and key shapes instead; the keys and icons are not Apple's.
- **Narrow windows** (under 760 px): there is no room beside the results, so the keyboard opens above them with OK in the field.

## States

### Loading shows where the results will be
- **Decision:** grey card shapes when there is nothing to show yet. When there are results, they stay and a thin amber line moves above them.
- **Source:** HIG, Loading: "consider showing placeholder text, graphics, or animations as content loads". HIG, Accessibility: "Be cautious with fast-moving and blinking animations", so the shapes fade slowly.
- **Why here:** results change with every few letters. Emptying the page each time would make it flicker.
- **Not done:** a percentage or time left, because the core doesn't report progress.

### An error says what happened and what to do
- **Decision:** after 10 seconds without an answer: "The search got no answer", with "Try again". If older results are on screen they stay, with one line saying which text they belong to. An answer that comes after the error is still used.
- **Source:** the 10 seconds are from the brief. The rest is my own judgement. HIG, Accessibility advises to "minimize use of time-boxed interface elements", so the error stays until you act or an answer comes.
- **Why here:** the core can be busy or offline, and `LoadingOverlay` words it the same way.
- **Not done:** trying again automatically. It would put more load on a core that is already behind.

### No results offers a way on
- **Decision:** the text you searched for is repeated. With a filter on, "Search everything" searches again under All.
- **Source:** HIG, Searching: "Clearly display the current scope of a search." The button is my own judgement.
- **Why here:** a forgotten filter is the likeliest reason for an empty page.
- **Not done:** switching to All automatically, because that would undo a choice you made.

## Accessibility

- **Contrast:** the weakest text (`Theme.textFaint` in the search field) is 4.7:1. HIG, Accessibility asks for at least 4.5:1.
- **Not only color:** the filter in use also has an underline and heavier text. TV shows say "TV" in words.
- **Size:** titles, filters and letters on the keys are 23 px or larger on a 1080p TV, the tvOS minimum in HIG, Accessibility. The filters and the keys are 56 px high, its minimum for controls. Years are smaller (21 px).
- **Screen readers:** the field, filters, buttons and cards have names and roles, and the number of results is announced (Qt 6.8 or newer). I have not tested this with a screen reader.
- **Not done:** a setting for less motion. FrandsenTV has none today, and it should cover the whole app.

# Lights and air purifier: design decisions

Same format as above. The controls come from the project owner's [night app](https://github.com/Mikkel-Frandsen/night-app).

### A small panel, not a page
- **Decision:** a bulb at the end of the top bar opens a panel in the corner under it.
- **Source:** my own judgement.
- **Why here:** dimming the light is a few seconds' work on the way to a film, and the page stays where it was.
- **Not done:** a button in the player. The panel is only in the top bar for now. Also no bulb at all when the app has no `roomControl`.

### Left and Right dim, OK turns on and off
- **Decision:** steps of 10%, with 5% and 1% at the bottom. Left stops at 1% and never turns the light off. Right on a light that is off turns it on as bright as it was.
- **Source:** my own judgement. It works like the options in Settings.
- **Why here:** the lowest levels matter most at night. An off by accident would leave you in the dark.
- **Not done:** colours and scenes. The night app has none either.

### The purifier waits for OK
- **Decision:** Left and Right only pick Off, Sleep, Medium or Turbo, and OK sets it. An amber line marks what it does now, and blinks until the purifier has confirmed.
- **Source:** my own judgement.
- **Why here:** each change goes through Philips' cloud and takes seconds, so walking past Turbo must not start it.
- **Not done:** Auto. The AC0650 doesn't seem to have it. One project lists 1 as Auto, but [another](https://github.com/atdr/homebridge-philipsair-platform) says it is Medium.

### Connected only while the panel is open
- **Decision:** opening the panel connects and reads the state, closing it finishes the last change and disconnects.
- **Source:** the night app does the same after each command.
- **Why here:** the phone may not get in while the TV holds the connection to a light.
- **Not done:** staying connected, which would make the panel open faster.

### Errors stand on the row they belong to
- **Decision:** a light that can't be reached says why on its own row, and OK tries again. The purifier keeps working, and the other way round.
- **Source:** the night app's rule that one failure never holds up the rest.
- **Why here:** they use different radios and servers, so one often works when the other doesn't.
- **Not done:** a pop-up message.
