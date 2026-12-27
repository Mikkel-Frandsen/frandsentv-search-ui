.pragma library
// FrandsenTV look (sketch A). Import with:  import "Theme.js" as Theme
// (from pages/: import "../components/Theme.js" as Theme)

var bg          = "#0F1014"   // page background, also the scrim colour
var surface     = "#1A1C22"   // empty artwork, chips
var surfaceHi   = "#2A2D35"   // secondary buttons
var text        = "#E6E6E6"   // body text
var textStrong  = "#FFFFFF"   // titles, focused things
var textDim     = "#A9ADB5"   // metadata
var textFaint   = "#7D828B"   // hints
var accent      = "#E8A33D"   // progress bars, labels, selected season

var focusScale  = 1.1
// Card size, row title, hero title/description and top bar sizes moved to the
// Settings screen (gear in the top bar). Read them as Ui.cardScale, Ui.rowTitleSize ...
// with `import FrandsenTV.Ui 1.0`; defaults are in UiSettings.h.
// Text size multiplier for the rest of the home page hero (label, metadata, hint).
var textScale   = 1.6
function fs(px) { return Math.round(px * textScale) }
var focusRing   = 3           // px, white ring around the focused card
var anim        = 160         // ms for focus scale

// Room a card row leaves around its cards for the focused card's scale + ring,
// for a given card scale. Same for every row (from the widest card), so all
// rows line up on the left. Use as Theme.edgeFor(Ui.cardScale).
function edgeFor(scale) {
    return Math.max(16, Math.ceil(256 * scale * (focusScale - 1) / 2) + focusRing + 2)
}

var tmdb = "https://image.tmdb.org/t/p/"

// TMDB path ("/abc.jpg") or a full URL -> image URL, "" if none
function img(path, size) {
    if (!path) return ""
    if (path.indexOf("http") === 0 || path.indexOf("file:") === 0) return path
    return tmdb + size + path
}

// The backdrop field, whatever the core calls it
function backdropOf(item) {
    if (!item) return ""
    return item.backdrop || item.backdrop_path || ""
}
