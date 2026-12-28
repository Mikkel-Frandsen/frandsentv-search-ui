# Search page demo

Runs `pages/SearchPage.qml` on its own, with a mock backend instead of the core.

On Arch Linux:

```sh
git clone https://github.com/Mikkel-Frandsen/frandsentv-search-ui.git   # skip if you have it
cd frandsentv-search-ui
sudo pacman -S --needed base-devel cmake ninja qt6-base qt6-declarative qt6-websockets
cmake -S mock -B build -G Ninja
cmake --build build
./build/search-demo
```

Needs Qt 6.7 or newer (`MediaCard.qml` already does). QML is read from the source
folder: after a QML change, just start it again.

| Option | |
|---|---|
| `--app` | the whole app (`Main.qml`) with stand-ins for its C++ parts, to try the top bar, Settings and Back |
| `--app --room` | the same, but the bulb in the top bar controls your real lights and purifier, see [room/README.md](../room/README.md) |
| `--fullscreen` | like on the TV; F11 toggles it |
| `--delay 300` | answer every request after 300 ms, in order |
| `--generated-art` | draw all images locally, without TMDB |

By default every other request takes 1.8 s and the rest 0.25 s, so answers overtake
each other. The terminal shows each request, each answer, and `resultSelected(...)`.
All answers with the best 20 matches, the other filters with everything they have.
To see which answers the page throws away, start it with `QT_LOGGING_RULES="qml.debug=true"`.

Words that make the backend misbehave:

| Search for | |
|---|---|
| `timeout` | never answered: the error comes after 10 s |
| `flaky` | first request unanswered, "Try again" works |
| `slow` | answered after 12 s, just after the error |
| `zzz` | no results |

Titles, years and ids are mock data typed in by hand. Some posters come from TMDB,
the others are drawn. Three titles (Batman Forever, The Matrix Revolutions, The Wire)
and every fourth person have no picture on purpose, to show the placeholders.

## Stand-ins

`stubs/`, `CoreStub.qml` and `RoomStub.qml` replace the app's C++ types with just enough QML to run
`Main.qml` here: made-up rows, an empty web view, a black player. The real app doesn't
use them. Setting values are made up too, and nothing is saved.

## Tests

```sh
ctest --test-dir build --output-on-failure
```
