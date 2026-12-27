import QtQuick
import "../Theme.js" as Theme
import FrandsenTV.Ui 1.0

// Sketch of PlayerControls over a paused frame, drawn from the same Ui values. 1920x1080, shown scaled.
Item {
    id: page
    width: 1920; height: 1080
    clip: true
    property bool longTitle: false
    readonly property var marks: ({
        longTitle: title, playerTitleSize: title, playerBarSize: bar, playerButtonScale: buttons,
        subSize: subText, subMarginY: subText, subBox: subText
    })
    readonly property real bk: Ui.playerButtonScale
    // mpv sizes subtitles against a 720 px tall frame
    readonly property real subPx: Ui.subSize * height / 720
    readonly property real subMargin: Ui.subMarginY * height / 720

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#3B4A5A" }
            GradientStop { position: 1.0; color: "#0B0D10" }
        }
    }

    // Subtitle line. mpv draws it at the bottom of the video, above the controls only by margin.
    Rectangle {
        id: subText
        z: 2                                  // mpv draws subtitles over everything
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: page.subMargin
        width: subLabel.implicitWidth + (boxed ? 24 : 0)
        height: subLabel.implicitHeight + (boxed ? 8 : 0)
        readonly property bool boxed: Number(Ui.subBox) > 0.5
        color: boxed ? "#C0000000" : "transparent"
        Text {
            id: subLabel
            anchors.centerIn: parent
            text: "We have to get out of here."
            color: "white"
            font.pixelSize: Math.round(page.subPx)
            font.weight: Font.DemiBold
            style: parent.boxed ? Text.Normal : Text.Outline
            styleColor: "black"
        }
    }

    Rectangle {
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: parent.height * 0.55
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#000F1014" }
            GradientStop { position: 1.0; color: "#E60F1014" }
        }
    }

    Column {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom
            leftMargin: 96; rightMargin: 96; bottomMargin: Math.round(page.height * 0.07) + 220 }
        spacing: 14
        Text { text: "PAUSED"; color: Theme.accent; font.pixelSize: 15; font.bold: true; font.letterSpacing: 2 }
        Text {
            id: title
            width: parent.width * 0.7
            text: page.longTitle ? "Star Wars: Andor \u2013 The Final Chapter of the Rebellion" : "Severance"
            color: Theme.textStrong; font.pixelSize: Math.round(Ui.playerTitleSize); font.bold: true
            elide: Text.ElideRight
        }
        Text { width: parent.width * 0.7; text: "S1:E4  \u00B7  The You You Are"; color: Theme.text
            font.pixelSize: Math.round(Ui.playerTitleSize * 0.6); font.weight: Font.DemiBold; elide: Text.ElideRight }
    }
    Column {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom
            leftMargin: 96; rightMargin: 96; bottomMargin: Math.round(page.height * 0.07) }
        spacing: 14
        Item {
            id: bar
            width: parent.width; height: Math.max(28, Ui.playerBarSize * 2 + 8)
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: Math.round(Ui.playerBarSize * 2); radius: height / 2; color: "#33FFFFFF"
                Rectangle { width: parent.width * 0.38; height: parent.height; radius: parent.radius; color: Theme.accent }
            }
            Rectangle { width: 20; height: 20; radius: 10; color: Theme.textStrong
                anchors.verticalCenter: parent.verticalCenter; x: parent.width * 0.38 - 10 }
        }
        Item {
            width: parent.width; height: 22
            Text { text: "21:04"; color: Theme.text; font.pixelSize: 17; font.weight: Font.DemiBold }
            Text { anchors.right: parent.right; text: "-34:06"; color: Theme.textDim; font.pixelSize: 17 }
        }
        Item { width: 1; height: 4 }
        Row {
            id: buttons
            spacing: 12
            Repeater {
                model: ["\u23EF", "Other stream", "Subtitles", "Audio", "Next episode"]
                Rectangle {
                    required property string modelData
                    required property int index
                    height: Math.round(52 * page.bk)
                    width: Math.max(Math.round(72 * page.bk), bt.implicitWidth + Math.round(44 * page.bk))
                    radius: height / 2
                    color: index === 0 ? Theme.textStrong : "#33FFFFFF"
                    Text { id: bt; anchors.centerIn: parent; text: parent.modelData
                        color: parent.index === 0 ? Theme.bg : Theme.text; font.pixelSize: Math.round(18 * page.bk) }
                }
            }
        }
    }
}
