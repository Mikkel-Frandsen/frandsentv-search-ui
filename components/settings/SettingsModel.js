.pragma library
// What the Settings screen shows: one entry per page, each with only its own options.
//
// kind "px":     the value is a pixel size, shown as "40 px".
// kind "scale":  stored as a multiplier, shown as a percentage of its default (100% = untouched).
// kind "num":    a whole number, shown as is ("5").
// kind "slider": 0..100, drawn as a track with a knob.
// kind "choice": an index into `options`.
// kind "check":  a switch, 1 = on.
// preview: true  -> not a Ui value at all; only changes the sketch (SettingsScreen.longTitle).
//
// Adding an option: one line here + use Ui.<key> in that page's QML + its default in UiSettings.h.
// `why` is the text under the preview. The sketch outlines the part named by `key`
// (each Preview*.qml lists its parts in `marks`).

var longTitleOption = { key: "longTitle", label: "Two-line title", kind: "check", preview: true,
    why: "Swaps in a long title so you can see how the page looks when it wraps. Only changes this preview, nothing is saved." }

var pages = [
    { id: "home", name: "Home & rows", sub: "Home, TV Shows, Movies", preview: "PreviewHome.qml", sections: [
        { title: "Preview only", items: [ longTitleOption ] },
        { title: "Hero", items: [
            { key: "heroGap",       label: "Space above",      kind: "px", step: 4, min: 0,  max: 300, why: "Gap between the top bar and the hero text." },
            { key: "heroLabelSize", label: "Row name size",    kind: "px", step: 1, min: 12, max: 48,  why: "The orange row name above the big title." },
            { key: "titleSize",     label: "Title size",       kind: "px", step: 4, min: 32, max: 160, why: "The big title." },
            { key: "heroMetaSize",  label: "Metadata size",    kind: "px", step: 1, min: 12, max: 56,  why: "The \u201C2021 \u00B7 Drama\u201D line." },
            { key: "descSize",      label: "Description size", kind: "px", step: 1, min: 14, max: 56,  why: "The description under the title." },
            { key: "heroShowDesc",  label: "Show description", kind: "check", why: "Turn off for a cleaner hero with only the title and metadata." }
        ]},
        { title: "Rows", items: [
            { key: "rowTitleSize", label: "Row title size", kind: "px",    step: 2, min: 16, max: 90,  why: "\u201CContinue watching\u201D, \u201CTrending\u201D and the other row names." },
            { key: "cardScale",    label: "Card size",      kind: "scale", step: 5, min: 50, max: 160, why: "Cards in every row. Smaller cards fit more rows on screen." },
            { key: "cardGap",      label: "Card spacing",   kind: "px",    step: 2, min: 4,  max: 60,  why: "Space between the cards in a row." }
        ]},
        { title: "Top 10", items: [
            { key: "top10Country",    label: "Country",            kind: "choice", options: ["Denmark", "USA"], why: "Which country every Top 10 row uses." },
            { key: "top10HomeSeries", label: "Series row on Home", kind: "check", why: "Shows the Top 10 series row on Home." },
            { key: "top10HomeMovies", label: "Movies row on Home", kind: "check", why: "Shows the Top 10 movies row on Home." }
        ]}
    ]},
    { id: "details", name: "Details", sub: "Movie and show pages", preview: "PreviewDetails.qml", sections: [
        { title: "Preview only", items: [ longTitleOption ] },
        { title: "Header", items: [
            { key: "detailsTitleSize", label: "Title size",       kind: "px", step: 4, min: 24, max: 160, why: "The big title. Shows keep it on one line, movies wrap to two." },
            { key: "detailsMetaSize",  label: "Metadata size",    kind: "px", step: 1, min: 12, max: 56,  why: "The \u201C2021 \u00B7 Drama \u00B7 3 seasons\u201D line." },
            { key: "detailsDescSize",  label: "Description size", kind: "px", step: 1, min: 12, max: 56,  why: "The description, and the episode line above it." }
        ]},
        { title: "Cast & crew", items: [
            { key: "castPhotoSize", label: "Photo size",     kind: "px",  step: 4, min: 48, max: 140, why: "Round photos in the Cast & crew row." },
            { key: "castCount",     label: "People visible", kind: "num", step: 1, min: 3,  max: 9,   why: "How many people fit in the row at once." }
        ]},
        { title: "Seasons & More like this", items: [
            { key: "seasonTitleSize", label: "Season tab size", kind: "px",    step: 1, min: 12, max: 48,  why: "The \u201CSeason 1\u201D and \u201CMore like this\u201D tabs." },
            { key: "episodeScale",    label: "Card size",       kind: "scale", step: 5, min: 50, max: 200, why: "Episode cards and the \u201CMore like this\u201D cards, which are always the same size." }
        ]}
    ]},
    { id: "person", name: "People", sub: "Person page", preview: "PreviewPerson.qml", sections: [
        { title: "Preview only", items: [ longTitleOption ] },
        { title: "Profile", items: [
            { key: "personPhotoSize", label: "Photo size", kind: "px", step: 8, min: 64, max: 280, why: "The round photo at the top." },
            { key: "personNameSize",  label: "Name size",  kind: "px", step: 2, min: 28, max: 110, why: "The person\u2019s name." },
            { key: "personRoleSize",  label: "Role size",  kind: "px", step: 1, min: 12, max: 36,  why: "\u201CDIRECTOR \u00B7 ACTOR\u201D above the name." }
        ]},
        { title: "Filters", items: [
            { key: "personChipScale", label: "Filter chip size", kind: "scale", step: 5, min: 70, max: 160, why: "The All / Movies / TV, department and Sort chips." }
        ]},
        { title: "Grid", items: [
            { key: "personColumns",       label: "Posters per row",   kind: "num", step: 1, min: 4,  max: 10, why: "Columns in the poster grid. Fewer columns means bigger posters." },
            { key: "personCardTitleSize", label: "Poster title size", kind: "px",  step: 1, min: 12, max: 30, why: "The title under each poster. The year and score line follows it." }
        ]}
    ]},
    { id: "player", name: "Player", sub: "Controls and subtitles", preview: "PreviewPlayer.qml", sections: [
        { title: "Preview only", items: [ longTitleOption ] },
        { title: "Controls", items: [
            { key: "playerTitleSize",   label: "Title size",   kind: "px",    step: 2, min: 20, max: 72,  why: "The title above the seek bar. The episode line follows it." },
            { key: "playerBarSize",     label: "Seek bar",     kind: "px",    step: 1, min: 2,  max: 14,  why: "Thickness of the seek bar. It doubles while it has focus." },
            { key: "playerButtonScale", label: "Button size",  kind: "scale", step: 5, min: 70, max: 160, why: "Play/pause, \u201COther stream\u201D, \u201CNext episode\u201D and the track chips." }
        ]},
        { title: "Subtitles", items: [
            { key: "subSize",    label: "Subtitle size",   kind: "px",    step: 2, min: 20, max: 90,  why: "mpv sub-font-size. Needs the small MpvObject addition (see INSTALL.md)." },
            { key: "subMarginY", label: "Subtitle height", kind: "px",    step: 4, min: 0,  max: 200, why: "How far above the bottom edge (mpv sub-margin-y)." },
            { key: "subBox",     label: "Dark box behind", kind: "check", why: "A dark box behind the subtitles instead of an outline." }
        ]}
    ]},
    { id: "games", name: "Games", sub: "Systems and box art", preview: "PreviewGames.qml", sections: [
        { title: "Heading", items: [
            { key: "gamesGap",       label: "Space above", kind: "px", step: 4, min: 0,  max: 300, why: "Gap above \u201CGAMES\u201D." },
            { key: "gamesLabelSize", label: "Label size",  kind: "px", step: 1, min: 12, max: 48,  why: "The orange \u201CGAMES\u201D (and \u201CSTARTING\u201D while a game opens)." },
            { key: "gamesCountSize", label: "Count size",  kind: "px", step: 2, min: 16, max: 90,  why: "\u201C212 games\u201D." }
        ]},
        { title: "Grid", items: [
            { key: "gamesCardScale", label: "Box art size",   kind: "scale", step: 5, min: 50, max: 160, why: "Box art cards and their titles." },
            { key: "gamesListSize",  label: "List text size", kind: "px",    step: 1, min: 14, max: 40,  why: "Recently played, Favourites and the systems on the left." }
        ]}
    ]},
    { id: "apps", name: "Apps", sub: "YouTube, JetPunk, Wordle", preview: "PreviewApps.qml", sections: [
        { title: "Heading", items: [
            { key: "appsGap",       label: "Space above", kind: "px", step: 4, min: 0,  max: 300, why: "Gap above \u201CAPPS\u201D." },
            { key: "appsLabelSize", label: "Label size",  kind: "px", step: 1, min: 12, max: 48,  why: "The orange \u201CAPPS\u201D." },
            { key: "appsCountSize", label: "Count size",  kind: "px", step: 2, min: 16, max: 90,  why: "\u201C3 apps\u201D." }
        ]},
        { title: "Tiles", items: [
            { key: "appsCardScale", label: "Tile size",      kind: "scale", step: 5, min: 50, max: 160, why: "The 16:9 app tiles." },
            { key: "appsNameSize",  label: "App name size",  kind: "px",    step: 1, min: 16, max: 56,  why: "The app name under the tiles. The one-liner follows it." }
        ]}
    ]},
    { id: "search", name: "Search", sub: "Search page", preview: "PreviewSearch.qml", sections: [
        { title: "Preview only", items: [ longTitleOption ] },
        { title: "Top", items: [
            { key: "searchBarScale", label: "Search field size", kind: "scale", step: 5, min: 70, max: 130, why: "The search field and the filters under it." }
        ]},
        { title: "Keyboard", items: [
            { key: "searchKeyScale", label: "Keyboard size", kind: "scale", step: 5, min: 70, max: 130, why: "The keys on the left. A smaller keyboard leaves more room for the results." }
        ]},
        { title: "Results", items: [
            { key: "searchColumns",   label: "Results per row", kind: "num", step: 1, min: 4,  max: 9,  why: "Fewer results per row means bigger posters. Small windows may fit fewer." },
            { key: "searchTitleSize", label: "Title size",      kind: "px",  step: 1, min: 14, max: 36, why: "The title or name under each result. The year follows it." }
        ]}
    ]},
    { id: "topbar", name: "Top bar", sub: "Shared by every page", preview: "PreviewHome.qml", sections: [
        { title: "Top bar", items: [
            { key: "navScale",    label: "Bar size",     kind: "scale",  step: 5, min: 70, max: 200, why: "Height of the top bar and its pills." },
            { key: "navTextSize", label: "Text size",    kind: "px",     step: 1, min: 12, max: 48,  why: "Home / TV Shows / Movies \u2026 text." },
            { key: "navTabsPos",  label: "Tab position", kind: "slider", step: 5, min: 0,  max: 100, why: "Moves the tabs from the left edge towards \u201CEdit rows\u201D." }
        ]}
    ]}
]

// Every option of a page in order, as the list shows them
function flat(page) {
    var out = []
    for (var s = 0; s < page.sections.length; ++s)
        for (var i = 0; i < page.sections[s].items.length; ++i) {
            var it = page.sections[s].items[i]
            out.push({ section: page.sections[s].title, first: i === 0, it: it })
        }
    return out
}
