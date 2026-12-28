pragma Singleton
import QtQuick

// Stand-in for the app's UiSettings (C++). The values are made up for the demo,
// except search*, whose defaults the real UiSettings.h needs too. Nothing is saved.
QtObject {
    id: ui
    property real heroGap: 40
    property real heroLabelSize: 26
    property real titleSize: 84
    property real heroMetaSize: 26
    property real descSize: 26
    property real heroShowDesc: 1
    property real rowTitleSize: 30
    property real cardScale: 1
    property real cardGap: 20
    property real top10Country: 0
    property real top10HomeSeries: 1
    property real top10HomeMovies: 1
    property real detailsTitleSize: 72
    property real detailsMetaSize: 24
    property real detailsDescSize: 24
    property real castPhotoSize: 88
    property real castCount: 6
    property real seasonTitleSize: 22
    property real episodeScale: 1
    property real personPhotoSize: 160
    property real personNameSize: 64
    property real personRoleSize: 20
    property real personChipScale: 1
    property real personColumns: 7
    property real personCardTitleSize: 17
    property real playerTitleSize: 36
    property real playerBarSize: 5
    property real playerButtonScale: 1
    property real subSize: 44
    property real subMarginY: 40
    property real subBox: 0
    property real gamesGap: 20
    property real gamesLabelSize: 22
    property real gamesCountSize: 40
    property real gamesCardScale: 1
    property real gamesListSize: 20
    property real appsGap: 20
    property real appsLabelSize: 22
    property real appsCountSize: 40
    property real appsCardScale: 1
    property real appsNameSize: 28
    property real searchBarScale: 1
    property real searchKeyScale: 1
    property real searchColumns: 6
    property real searchTitleSize: 23
    property real navScale: 1
    property real navTextSize: 18
    property real navTabsPos: 0

    property var defaults: ({})
    Component.onCompleted: {
        const d = {}
        for (const key of Object.keys(ui)) if (typeof ui[key] === "number") d[key] = ui[key]
        defaults = d
    }
}
