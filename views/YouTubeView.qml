
import QtQuick
import QtCore
import QtWebEngine
import FrandsenTV.YouTube 1.0

// Full-screen YouTube TV interface (youtube.com/tv) with ads stripped.
// Remote keys go straight to the page: arrows, Enter (OK), Esc/Back.
//   Esc/Back on the home screen  -> leave YouTube
//   Home key                     -> leave YouTube from anywhere
//   Menu or Ctrl+M on a video    -> play this video in mpv instead (backup if an ad gets through)
FocusScope {
    id: root

    signal closed()
    signal playInMpv(string url, string id)

    // Chromecast with Google TV (Cobalt). The older Tizen TV user agent made YouTube draw
    // black boxes behind all text. Fallback if YouTube ever rejects this one (PS4):
    // "Mozilla/5.0 (PS4; Leanback Shell) Gecko/20100101 Firefox/65.0 LeanbackShell/01.00.01.75 Sony PS4/ (PS4, , no, CH)"
    property string userAgent: "Mozilla/5.0 (Linux; Android 12) Cobalt/25.lts.30.1034943-gold (unlike Gecko) v8/8.8.278.17-jit gles Starboard/15, Google_ATV_arm64_2024/STT1.231215.001 (Google, Chromecast, Wireless) com.google.android.youtube.tv/4.40.303"

    // Where we are inside YouTube, e.g. "/watch?v=dQw4w9WgXcQ".
    // Normally the part after '#'. Some screens (Shorts) can change the real path instead,
    // e.g. ".../tv/shorts/ID" with no '#', so in that case use the path after "/tv".
    readonly property string route: {
        const s = web.url.toString()
        const i = s.indexOf("#")
        if (i >= 0)
            return s.substring(i + 1)
        const m = s.match(/^https?:\/\/[^\/]+\/tv(\/[^#]*)?$/)
        if (m)
            return (m[1] || "").replace(/^\/$/, "")
        return s            // not a youtube.com/tv URL at all: never "home"
    }
    // The page reports (every half second) whether a video is on screen.
    // Shorts and Shorts comments can sit on top of the home screen without changing the URL,
    // so the URL alone can't tell them apart from home.
    property bool videoOnScreen: false
    // Only the real YouTube home screen. Every other screen (videos, Shorts, comments, search,
    // channels, Subscriptions, Library, settings) gets Back itself and goes back inside YouTube.
    readonly property bool atHome: (route === "" || route === "/") && !videoOnScreen
    readonly property string videoId: {
        let m = route.match(/^\/watch\?(?:.*&)?v=([\w-]{11})/)
        if (!m)
            m = route.match(/\/shorts\/([\w-]{11})/)
        return m ? m[1] : ""
    }

    property bool started: false

    // Optional: a real ad blocker. Needs Qt 6.10+ (Chrome extension support, Manifest V3 only).
    // Unzip uBlock Origin Lite (github.com/uBlockOrigin/uBOL-home/releases, the chromium zip)
    // into this folder. If the folder is missing or Qt is older, this is skipped.
    // Off for now: enabling uBO Lite crashed the app on Qt 6.10. Set to true to try again.
    property bool useExtension: false
    property url extensionDir: StandardPaths.writableLocation(StandardPaths.AppDataLocation) + "/extensions/uBOLite"

    function open() {
        if (!started) {
            web.url = "https://www.youtube.com/tv"
            started = true
        }
        visible = true
        web.forceActiveFocus()
    }

    function close() {
        pauseVideo()
        visible = false
        closed()
    }

    // Called when mpv closes and we come back here
    function resume() {
        web.forceActiveFocus()
    }

    function pauseVideo() {
        web.runJavaScript("document.querySelectorAll('video').forEach(v => v.pause())")
    }

    visible: false

    WebEngineProfile {
        id: ytProfile
        storageName: "youtube"                 // keeps your sign-in between runs
        offTheRecord: false
        persistentCookiesPolicy: WebEngineProfile.ForcePersistentCookies
        httpUserAgent: root.userAgent

        // The ad script itself is installed from C++ (YouTubeSupport)
        Component.onCompleted: {
            try {
                if (!root.useExtension) {
                    console.log("[YouTube] uBO Lite disabled (useExtension: false)")
                } else if (ytProfile.extensionManager) {
                    const dir = root.extensionDir.toString().replace(/^file:\/\//, "")
                    console.log("[YouTube] loading extension from", dir)
                    ytProfile.extensionManager.loadExtension(dir)
                } else {
                    console.log("[YouTube] this Qt has no extension support (needs 6.10+)")
                }
            } catch (e) {
                console.log("[YouTube] extension setup failed:", e)
            }
        }
    }

    // Extensions load disabled; switch it on once loaded
    Connections {
        target: ytProfile.extensionManager ?? null
        ignoreUnknownSignals: true
        function onLoadFinished(extension) {
            console.log("[YouTube] extension", extension.name, "loaded:", extension.isLoaded, extension.error)
            if (extension.isLoaded && root.useExtension)
                ytProfile.extensionManager.setExtensionEnabled(extension, true)
        }
    }

    // Attaches the C++ request filter and ad script to the profile. Done after
    // the profile is fully created: touching it earlier can crash QtWebEngine.
    YouTubeSupport { id: support }
    Component.onCompleted: Qt.callLater(() => support.profile = ytProfile)

    // YouTube's TV interface is laid out for a 1920x1080 screen. Keep the view 16:9
    // (black bars if the window isn't) and zoom so the page always sees 1920x1080.
    Rectangle {
        anchors.fill: parent
        color: "black"
    }

    WebEngineView {
        id: web
        anchors.centerIn: parent
        width: Math.min(root.width, root.height * 16 / 9)
        height: width * 9 / 16
        zoomFactor : 5
        //zoomFactor: Math.max(0.25, height / 1080)
        focus: true
        profile: ytProfile
        backgroundColor: "black"

        onUrlChanged: console.log("[YouTube]", url, "route:", root.route)
        // Chromium can reset the zoom after a page load; put it back
        onLoadingChanged: loadRequest => {
            if (loadRequest.status === WebEngineView.LoadSucceededStatus) {
                zoomFactor = 5
                // When YouTube's exit dialog says "Yes" it tries to close the window; leave YouTube instead
                web.runJavaScript("window.close = () => console.log('[FrandsenTV] exit');")
            }
            //zoomFactor = Qt.binding(() => Math.max(0.25, height / 1080))
        }
        onFullScreenRequested: request => request.accept()
        onJavaScriptConsoleMessage: (level, message, line, source) => {
            if (message === "[FrandsenTV] exit")
                root.close()                        // YouTube's own "Exit YouTube?" -> Yes
            else if (message.indexOf("[FrandsenTV adblock]") === 0)
                console.log(message)
        }
    }

    // Is a video (normal, Shorts, or Shorts with comments open) showing on the page?
    // Hidden/empty <video> elements on the home screen have no size or no source, so they don't count.
    Timer {
        interval: 500
        repeat: true
        running: root.visible && root.started
        onTriggered: web.runJavaScript(
            "Array.from(document.querySelectorAll('video')).some(v => " +
            "  v.offsetWidth > 0 && v.offsetHeight > 0 && (v.currentSrc || v.src) && !v.ended && " +
            "  getComputedStyle(v).visibility !== 'hidden')",
                result => {
                const onScreen = result === true
                if (onScreen !== root.videoOnScreen) {
                    root.videoOnScreen = onScreen
                    console.log("[YouTube] video on screen:", onScreen)
                }
            })
    }

    Shortcut {
        sequences: ["Esc", "Back"]
        enabled: root.visible && root.atHome
        onActivated: root.close()
    }

    Shortcut {
        sequences: ["Home Page"]
        enabled: root.visible
        onActivated: root.close()
    }

    Shortcut {
        sequences: ["Menu", "Ctrl+M"]
        enabled: root.visible && root.videoId !== ""
        onActivated: {
            root.pauseVideo()
            root.playInMpv("https://www.youtube.com/watch?v=" + root.videoId, "youtube:" + root.videoId)
        }
    }
}

