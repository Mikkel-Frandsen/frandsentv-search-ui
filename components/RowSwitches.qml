import QtQuick
import QtQuick.Effects
import "Theme.js" as Theme

// The title of a row whose content can be switched, as quiet tabs. One switch per row:
//
//   My lists:   Continue Watching 5   Watchlist 7   Favorites 5
//   Top 10:     TOP 10 SERIES   [NETFLIX] [prime video] [Disney+] [HBO max] [tv+]
//
// The value in use is white (text) or in its brand colours (logo) with a short
// amber bar under it; the others are grey. Left/Right switch at once (select on
// focus, like tvOS), no OK needed. Down: back to the cards. Up isn't accepted,
// so the page moves up a row. picked(key, value) fires only when the value changes.
//
// An option with a `brand` ({ bg, ink }) is drawn as a logo badge. All badges
// are the same size and every logo is fitted into the same box inside it. With
// `logo` (image URL, for the brand background) and `logoMono` (white version,
// for the grey state) the real logos are used; without them the name is drawn
// in the brand's colours.
FocusScope {
    id: root

    property string label: ""            // amber words in front, e.g. "TOP 10 SERIES"
    // [{ key, value, options: [{ value, label, count?, brand?, logo?, logoMono? }] }]
    property var switches: []
    property real fontSize: 24
    property string chipStyle: "brand"   // logo chips in use: "brand" colour or "light" (white chip, dark logo)
    property bool rowActive: false       // the row (title or cards) has focus

    readonly property var tabSwitch: switches.length > 0 ? switches[0] : null
    readonly property int tabIndex: tabSwitch ? Math.max(0, tabSwitch.options.findIndex(o => o.value === tabSwitch.value)) : 0
    readonly property bool logos: !!tabSwitch && tabSwitch.options.length > 0 && !!tabSwitch.options[0].brand
    // Key hint the row shows at the right while the title has focus


    signal picked(string key, string value)
    signal exitDown()

    implicitWidth: tabRow.implicitWidth
    // Logo chips grow 12% when focused: leave room above and below so the page's
    // clipped list doesn't cut the grown chip
    readonly property int logoGrow: logos ? Math.ceil(tabRow.badgeH * 0.06) + 1 : 0
    implicitHeight: tabRow.implicitHeight + 2 * logoGrow

    readonly property int barGap: Math.round(fontSize * 0.65)      // room for the bar under a badge

    // Used by the page to put focus back after the row reloads
    function focusSwitch(i) { forceActiveFocus() }
    function pickTab(i) {
        if (!tabSwitch) return
        i = Math.max(0, Math.min(i, tabSwitch.options.length - 1))
        const v = tabSwitch.options[i].value
        if (v !== tabSwitch.value) picked(tabSwitch.key, v)
    }

    Keys.onLeftPressed: pickTab(tabIndex - 1)
    Keys.onRightPressed: pickTab(tabIndex + 1)
    Keys.onUpPressed: event => event.accepted = false
    Keys.onDownPressed: exitDown()

    Row {
        id: tabRow
        spacing: root.logos ? Math.round(root.fontSize * 0.45) : Math.round(root.fontSize * 0.1)
        // Text tabs without a label: the first tab's text lines up with the cards
        x: root.label || root.logos ? 0 : -padX
        y: root.logoGrow

        readonly property int padX: Math.round(root.fontSize * 0.5)
        readonly property int tabHeight: Math.round(root.fontSize * 1.75)
        readonly property int badgeH: Math.round(root.fontSize * 1.9)
        readonly property int badgeW: Math.round(badgeH * 2.2)

        // "TOP 10 SERIES"
        Text {
            visible: root.label !== ""
            anchors.verticalCenter: parent.verticalCenter
            rightPadding: Math.round(root.fontSize * 0.3)
            text: root.label.toUpperCase()
            color: Theme.accent
            opacity: root.rowActive ? 1.0 : 0.6
            font.pixelSize: Math.round(root.fontSize * 0.68)
            font.weight: Font.ExtraBold
            font.letterSpacing: 1.5
        }

        Repeater {
            model: root.tabSwitch ? root.tabSwitch.options : []
            delegate: Item {
                id: tab
                required property int index
                required property var modelData
                readonly property bool sel: index === root.tabIndex
                readonly property bool foc: sel && root.activeFocus
                readonly property bool isLogo: !!modelData.brand

                width: isLogo ? tabRow.badgeW : textTab.width
                height: isLogo ? tabRow.badgeH : tabRow.tabHeight
                anchors.verticalCenter: parent.verticalCenter
                z: foc ? 1 : 0
                scale: foc ? (isLogo ? 1.12 : 1.05) : 1.0
                Behavior on scale { NumberAnimation { duration: Theme.anim } }

                // ---- text tab ----
                Rectangle {
                    id: textTab
                    visible: !tab.isLogo
                    readonly property color ink: tab.foc || (tab.sel && root.rowActive) ? Theme.textStrong
                                               : tab.sel || root.activeFocus ? Theme.textDim
                                               : root.rowActive ? Theme.textFaint : "#565A62"
                    width: tabText.implicitWidth + 2 * tabRow.padX
                    height: tabRow.tabHeight
                    radius: Math.round(root.fontSize * 0.35)
                    color: tab.foc ? Theme.surfaceHi : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.anim } }

                    Row {
                        id: tabText
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -Math.round(root.fontSize * 0.08)
                        spacing: Math.round(root.fontSize * 0.25)
                        Text {
                            id: tabLabel
                            text: tab.modelData.label
                            color: textTab.ink
                            font.pixelSize: Math.round(root.fontSize)
                            font.weight: Font.Bold
                            Behavior on color { ColorAnimation { duration: Theme.anim } }
                        }
                        // Item count (My lists): is switching worth it?
                        Text {
                            visible: root.rowActive && tab.modelData.count !== undefined
                            anchors.baseline: tabLabel.baseline
                            text: tab.modelData.count ?? ""
                            color: Theme.textFaint
                            font.pixelSize: Math.round(root.fontSize * 0.63)
                            font.weight: Font.DemiBold
                        }
                    }
                }

                // ---- logo badge ----
                // The service in use: its chip fills with colour and grows a little.
                // No outline. chipStyle "brand": the service's own colour; "light": a
                // white chip with a dark logo (the tvOS look). Others: grey chip, dim logo.
                Rectangle {
                    id: badge
                    visible: tab.isLogo
                    anchors.fill: parent
                    radius: Math.round(height * 0.18)
                    readonly property var brand: tab.modelData.brand || ({ bg: Theme.surfaceHi, ink: "#FFFFFF" })
                    readonly property bool light: root.chipStyle === "light"
                    readonly property color fill: light ? "#F2F2F4" : brand.bg
                    // the logo goes dark on a light fill
                    readonly property bool darkLogo: tab.sel && (light || brand.ink === "#000000")
                    color: tab.sel ? fill : Theme.surface
                    opacity: root.rowActive ? 1.0 : (tab.sel ? 0.85 : 0.55)
                    border.width: tab.sel ? 0 : 1
                    border.color: "#12FFFFFF"
                    Behavior on color { ColorAnimation { duration: Theme.anim } }

                    // Logos come in very different shapes (a long wordmark, a stacked
                    // two-line mark, a small glyph). Fitting them all to one box makes the
                    // wide ones huge and the stacked ones tiny. Instead every logo gets
                    // about the same area, and only shrinks if it would overflow.
                    Item {
                        id: logoBox
                        anchors.centerIn: parent
                        readonly property real maxW: parent.width * 0.78
                        readonly property real maxH: parent.height * 0.66
                        readonly property real aspect: logoImg.sourceSize.height > 0
                            ? logoImg.sourceSize.width / logoImg.sourceSize.height : 2
                        // close to equal ink area: wide wordmarks get lower, tall marks taller
                        readonly property real wantH: maxH * 0.92 * Math.pow(aspect, -0.45)
                                                      * (tab.modelData.logoScale || 1)
                        readonly property real fit: Math.min(1, maxW / (wantH * aspect), maxH / wantH)
                        width: Math.round(wantH * aspect * fit)
                        height: Math.round(wantH * fit)

                        // Always the white (mono) logo; on a light chip it is drawn dark
                        readonly property string src: !tab.isLogo ? ""
                            : (tab.modelData.logoMono || tab.modelData.logo || "")

                        Image {
                            id: logoImg
                            anchors.fill: parent
                            source: logoBox.src
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true                           // clean when scaled down
                            asynchronous: true
                            opacity: tab.sel ? 1.0 : 0.5
                            visible: status === Image.Ready
                            layer.enabled: badge.darkLogo
                            layer.effect: MultiEffect { brightness: -0.92 }
                            Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                        }
                        // No logo image (or it failed): the name, same treatment
                        Text {
                            anchors.centerIn: parent
                            width: logoBox.maxW
                            height: logoBox.maxH
                            visible: logoImg.status !== Image.Ready
                            text: tab.modelData.label
                            color: badge.darkLogo ? "#111216" : "#FFFFFF"
                            opacity: logoImg.opacity
                            font.pixelSize: Math.round(logoBox.maxH * 0.8)
                            font.weight: Font.Black
                            fontSizeMode: Text.Fit          // shrinks long names into the same box
                            minimumPixelSize: 8
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }

                // The value in use: a short amber bar under it
                Rectangle {
                    visible: tab.sel && !tab.isLogo      // logo chips show it by their fill
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: tab.isLogo ? undefined : parent.bottom
                    anchors.bottomMargin: Math.round(root.fontSize * 0.12)
                    anchors.top: tab.isLogo ? parent.bottom : undefined
                    anchors.topMargin: Math.round(root.fontSize * 0.2)
                    width: tab.isLogo ? Math.round(parent.width * 0.32) : tabText.implicitWidth
                    height: Math.max(3, Math.round(root.fontSize * 0.13))
                    radius: height / 2
                    color: Theme.accent
                    opacity: root.rowActive ? 1.0 : 0.45
                }
            }
        }
    }
}
