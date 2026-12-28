import QtQuick
import ".."

// The whole app (Main.qml) with stand-ins for its C++ parts. Main.qml finds
// `coreClient` here, by its id.
QtObject {
    id: host
    required property var backend
    property bool startFullscreen: false

    property CoreStub core: CoreStub { id: coreClient; backend: host.backend }
    property Main window: Main {
        title: "FrandsenTV"
        visibility: host.startFullscreen ? Window.FullScreen : Window.Windowed
    }
}
