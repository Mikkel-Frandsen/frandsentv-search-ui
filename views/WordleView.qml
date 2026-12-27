import QtQuick
import QtWebEngine
import FrandsenTV.AdBlock 1.0

// Full-screen NYT Wordle, playable with only the TV remote.
//
// The web page never gets keyboard focus. Instead a small script in the page
// draws an orange cursor on its buttons and moves it with the arrows, so you
// type on Wordle's own on-screen keyboard and still see the green/yellow/grey
// letter colours. The same cursor also reaches the "Play" button, the cookie
// banner, the help and stats pop-ups and the header icons.
//
//   Arrows        move the cursor (Up from the keyboard reaches the header icons)
//   OK            press the selected button
//   Back / Esc    close an open pop-up, otherwise leave Wordle
//   Home          leave Wordle
//   A real keyboard also works: letters, Enter and Backspace type straight into the game.
FocusScope {
    id: root

    signal closed()

    property url startUrl: "https://www.nytimes.com/games/wordle/index.html"

    // 1.0 = normal size. Wordle is a narrow page, so it can be large on a TV.
    property real zoom: 1.6

    // Remote presses to run by themselves each time the page has loaded, in order:
    //   "up" "down" "left" "right"   move the cursor
    //   "ok"                         press the selected button
    //   "back"                       close an open pop-up
    //   "type:a" / "type:Enter" / "type:Backspace"   type on Wordle's keyboard
    //   "click:Play"                 press the button whose text or label is "Play"
    //   "wait:1000"                  pause, in ms
    // e.g. ["click:Play", "wait:800", "back"] skips the start screen and the help pop-up.
    property var startKeys: []
    property int keyDelay: 250      // ms between the steps above

    // Runs a list of steps like startKeys. Callable from outside too:
    //   wordleView.runKeys(["type:c", "type:r", "type:a", "type:n", "type:e", "type:Enter"])
    function runKeys(steps) {
        keyRunner.queue = keyRunner.queue.concat(steps)
        if (!keyRunner.running) keyRunner.start()
    }

    function runStep(step) {
        const arg = step.indexOf(":") > 0 ? step.slice(step.indexOf(":") + 1) : ""
        if (["up", "down", "left", "right"].includes(step)) nav("move('" + step + "')")
        else if (step === "ok") nav("press()")
        else if (step === "back") nav("back()")
        else if (step.startsWith("type:")) nav("typeKey(" + JSON.stringify(arg) + ")")
        else if (step.startsWith("click:")) nav("clickText(" + JSON.stringify(arg) + ")",
                r => { if (r !== true) console.log("[Wordle] no button", arg) })
        else if (step.startsWith("wait:")) keyRunner.interval = parseInt(arg) || keyDelay
        else console.log("[Wordle] unknown step", step)
    }

    Timer {
        id: keyRunner
        property var queue: []
        interval: root.keyDelay
        repeat: true
        onTriggered: {
            interval = root.keyDelay
            if (!queue.length) { stop(); return }
            const step = queue[0]
            queue = queue.slice(1)
            root.runStep(step)
        }
    }

    // Turn off to see the page with ads (e.g. if the game breaks)
    property bool blockAds: true

    // Hides the boxes ads leave behind once their requests are blocked.
    // Add selectors here if an empty box still shows.
    property string adCss: `
        ins.adsbygoogle,
        [id^="google_ads_iframe"],
        [id^="div-gpt-ad"],
        [data-google-query-id],
        iframe[src*="googlesyndication.com"],
        iframe[src*="doubleclick.net"],
        iframe[src*="media.net"],
        [id^="ad-"], [id*="-ad-"], [id$="-ad"],
        [class*="ad-container"], [class*="adContainer"], [class*="place-ad"],
        [class*="Ad-module"], [class*="pz-ad"],
        [data-testid*="ad-slot"], [data-testid="ad"],
        div:has(> [id^="google_ads_iframe"]),
        div:has(> iframe[src*="googlesyndication.com"]) {
            display: none !important;
        }`

    // Print the web page's own console messages (off: they're the NYT's ad/analytics noise)
    property bool logPage: false

    // Load the page the first time the view opens, not at startup
    property bool started: false

    function open() {
        if (!started) {
            web.url = startUrl
            started = true
        }
        visible = true
        hint.show()
        keys.forceActiveFocus()
    }

    function close() {
        visible = false
        closed()
    }

    visible: false

    // Runs one of the page helpers below (window.__tvnav.<call>)
    function nav(call, done) {
        web.runJavaScript("window.__tvnav ? window.__tvnav." + call + " : 'missing'",
            WebEngineScript.ApplicationWorld,
                result => { if (done) done(result) })
    }

    // Own profile, so the streak and stats (kept in the page's storage) survive restarts
    WebEngineProfile {
        id: wordleProfile
        storageName: "wordle"
        persistentCookiesPolicy: WebEngineProfile.ForcePersistentCookies
    }

    // Blocks requests to ad and tracking hosts (same blocker as JetPunk).
    // Attached after the profile is fully created (touching it earlier can crash).
    AdBlockSupport {
        id: adblock
        enabled: root.blockAds
        logBlocked: true            // prints "[AdBlock] blocked <host>" once per host
        extraHosts: []              // add hosts here if new ads show up in the log
    }
    Component.onCompleted: Qt.callLater(() => adblock.profile = wordleProfile)

    WebEngineView {
        id: web
        anchors.fill: parent
        profile: wordleProfile
        backgroundColor: "white"
        zoomFactor: root.zoom
        focus: false
        activeFocusOnPress: false                   // a mouse click must not steal the remote's keys
        settings.focusOnNavigationEnabled: false
        settings.showScrollBars: false

        Component.onCompleted: {
            const s = WebEngine.script()
            s.name = "frandsentv-remote-nav"
            s.injectionPoint = WebEngineScript.DocumentCreation
            s.worldId = WebEngineScript.ApplicationWorld
            s.runsOnSubFrames = false
            s.sourceCode = root.navScript
            web.userScripts.insert(s)

            if (!root.blockAds)
                return
            const css = JSON.stringify(root.adCss)
            const h = WebEngine.script()
            h.name = "frandsentv-hide-ads"
            h.injectionPoint = WebEngineScript.DocumentCreation
            h.worldId = WebEngineScript.ApplicationWorld
            h.runsOnSubFrames = false
            h.sourceCode = `(function () {
                function add() {
                    const st = document.createElement('style');
                    st.id = 'frandsentv-hide-ads';
                    st.textContent = ${css};
                    (document.head || document.documentElement).appendChild(st);
                }
                if (document.documentElement) add();
                else document.addEventListener('DOMContentLoaded', add, { once: true });
            })();`
            web.userScripts.insert(h)
        }

        // Chromium can reset the zoom after a page load; put it back
        onLoadingChanged: loadRequest => {
            if (loadRequest.status === WebEngineView.LoadSucceededStatus) {
                zoomFactor = root.zoom
                // give the page a moment to draw its buttons before the start presses
                if (root.startKeys.length)
                    root.runKeys(["wait:1500"].concat(root.startKeys))
            }
        }
        onFullScreenRequested: request => request.accept()
        // The NYT page logs a lot of its own ad/analytics noise ("js: ..."). Having
        // this handler stops Qt printing it. Set logPage: true to see it again.
        onJavaScriptConsoleMessage: (level, message, lineNumber, sourceID) => {
            if (root.logPage)
                console.log("[Wordle page]", message)
        }
        // Links that want a new tab (help articles, "More games") open in this view
        onNewWindowRequested: request => web.url = request.requestedUrl
    }

    // Takes every key while Wordle is open and turns it into cursor moves
    Item {
        id: keys
        focus: true

        Keys.onPressed: event => {
            switch (event.key) {
                case Qt.Key_Left:  root.nav("move('left')");  break
                case Qt.Key_Right: root.nav("move('right')"); break
                case Qt.Key_Up:    root.nav("move('up')");    break
                case Qt.Key_Down:  root.nav("move('down')");  break
                case Qt.Key_Return:
                case Qt.Key_Enter:
                case Qt.Key_Select:
                    // Remote OK presses the selected button; it is also Enter on a keyboard,
                    // and pressing the selected "Enter" key on Wordle's keyboard does the same.
                    root.nav("press()")
                    break
                case Qt.Key_Back:
                case Qt.Key_Escape:
                    // Close a pop-up if one is open, otherwise leave Wordle
                    root.nav("back()", closedPopup => { if (closedPopup !== true) root.close() })
                    break
                case Qt.Key_HomePage:
                    root.close()
                    break
                case Qt.Key_Backspace:
                    root.nav("typeKey('Backspace')")
                    break
                default:
                    if (/^[a-zA-Z]$/.test(event.text))
                        root.nav("typeKey('" + event.text.toLowerCase() + "')")
                    else
                        return              // leave other keys (volume, media) to the rest of the app
            }
            event.accepted = true
            hint.show()
        }
    }

    // Keeps a cursor on screen: after a guess, a pop-up opening or the page
    // changing, the old button may be gone, so pick a sensible new one.
    Timer {
        interval: 400
        repeat: true
        running: root.visible && !web.loading
        onTriggered: {
            root.nav("refresh()")
            if (!keys.activeFocus)          // e.g. after a mouse click on the page
                keys.forceActiveFocus()
        }
    }

    // "Loading…" while the page comes up
    Rectangle {
        anchors.fill: parent
        color: "#0F1014"
        visible: web.loading && web.loadProgress < 60
        Text {
            anchors.centerIn: parent
            text: "Loading Wordle…"
            color: "#E6E6E6"
            font.pixelSize: 32
        }
    }

    // Short reminder of the controls; fades out after a few seconds
    Rectangle {
        id: hint
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        width: hintText.implicitWidth + 48
        height: hintText.implicitHeight + 20
        radius: height / 2
        color: "#E6000000"
        opacity: 0
        Behavior on opacity { NumberAnimation { duration: 250 } }

        function show() {
            opacity = 1
            hideTimer.restart()
        }

        Timer { id: hideTimer; interval: 5000; onTriggered: hint.opacity = 0 }

        Text {
            id: hintText
            anchors.centerIn: parent
            text: "Arrows: move   ·   OK: press   ·   Back: close"
            color: "white"
            font.pixelSize: 22
        }
    }

    // Page helper, injected into every page load. Exposes window.__tvnav with
    // move(dir), press(), back(), refresh() and typeKey(k). It finds buttons on
    // screen by position, so it doesn't depend on Wordle's class names.
    readonly property string navScript: `(function () {
    if (window.__tvnav) return;
    const CLS = 'frandsentv-focus';
    const SEL = 'button, a[href], [role="button"], [data-key], summary, input[type="checkbox"], input[type="radio"]';
    let cur = null;

    function addStyle() {
        if (document.getElementById('frandsentv-nav-style')) return;
        const st = document.createElement('style');
        st.id = 'frandsentv-nav-style';
        st.textContent = '.' + CLS + ' { outline: 5px solid #E8A33D !important; outline-offset: 2px !important;'
            + ' box-shadow: inset 0 0 0 4px #E8A33D !important; }';
        (document.head || document.documentElement).appendChild(st);
    }
    if (document.documentElement) addStyle();
    document.addEventListener('DOMContentLoaded', addStyle, { once: true });

    // Buttons the user can actually see and press right now. Anything covered
    // by a pop-up fails the elementFromPoint test, so a pop-up's buttons win.
    function usable(el) {
        if (el.disabled || el.closest('[aria-hidden="true"], [inert]')) return false;
        const r = el.getBoundingClientRect();
        if (r.width < 4 || r.height < 4) return false;
        if (r.bottom <= 0 || r.right <= 0 || r.top >= innerHeight || r.left >= innerWidth) return false;
        const cs = getComputedStyle(el);
        if (cs.visibility === 'hidden' || cs.pointerEvents === 'none' || +cs.opacity === 0) return false;
        const x = Math.min(Math.max(r.left + r.width / 2, 0), innerWidth - 1);
        const y = Math.min(Math.max(r.top + r.height / 2, 0), innerHeight - 1);
        const hit = document.elementFromPoint(x, y);
        return !!hit && (hit === el || el.contains(hit));
    }
    function candidates() {
        return Array.from(document.querySelectorAll(SEL)).filter(el => {
            const outer = el.parentElement && el.parentElement.closest(SEL);
            return !(outer && outer !== el) && usable(el);
        });
    }

    function setCur(el) {
        if (cur && cur !== el) cur.classList.remove(CLS);
        cur = el;
        if (cur) cur.classList.add(CLS);
    }
    function label(el) {
        return ((el.getAttribute('aria-label') || '') + ' ' + (el.textContent || '')).trim();
    }
    // Where the cursor lands when it has nowhere better: a "Play"/"Accept"
    // style button if there is one, else the first key of the game keyboard.
    function pickDefault(list) {
        const want = /^(play|continue|accept all|accept|agree|allow all|got it|ok|start)$/i;
        return list.find(el => want.test((el.textContent || '').trim()))
            || list.find(el => el.getAttribute('data-key') === 'q')
            || list.find(el => el.hasAttribute('data-key'))
            || list[0];
    }

    function refresh() {
        const list = candidates();
        if (!list.length) { setCur(null); return 'none'; }
        if (!cur || !list.includes(cur)) setCur(pickDefault(list));
        return 'ok';
    }

    function scrollFrom(el, dy) {
        for (let p = el && el.parentElement; p; p = p.parentElement) {
            const cs = getComputedStyle(p);
            if (/(auto|scroll)/.test(cs.overflowY) && p.scrollHeight > p.clientHeight + 2) {
                p.scrollBy({ top: dy, behavior: 'smooth' });
                return;
            }
        }
        window.scrollBy({ top: dy, behavior: 'smooth' });
    }

    function move(dir) {
        const list = candidates();
        if (!list.length) { setCur(null); return 'none'; }
        if (!cur || !list.includes(cur)) { setCur(pickDefault(list)); return 'reset'; }
        const a = cur.getBoundingClientRect();
        const ax = a.left + a.width / 2, ay = a.top + a.height / 2;
        let best = null, bestScore = Infinity;
        for (const el of list) {
            if (el === cur) continue;
            const b = el.getBoundingClientRect();
            const bx = b.left + b.width / 2, by = b.top + b.height / 2;
            let main, cross;
            if (dir === 'left' || dir === 'right') {
                // stay on the same row: the two must overlap vertically
                if (b.bottom <= a.top + 2 || b.top >= a.bottom - 2) continue;
                main = dir === 'left' ? ax - bx : bx - ax;
                cross = Math.abs(by - ay);
            } else {
                main = dir === 'up' ? ay - by : by - ay;
                if (main < Math.min(a.height, b.height) / 2) continue;
                cross = Math.abs(bx - ax);
            }
            if (main <= 1) continue;
            const score = main + cross * 2;
            if (score < bestScore) { bestScore = score; best = el; }
        }
        if (best) {
            setCur(best);
            best.scrollIntoView({ block: 'nearest', inline: 'nearest' });
            return 'moved';
        }
        // Nothing further that way: scroll long pop-ups and pages instead
        if (dir === 'down' || dir === 'up') scrollFrom(cur, (dir === 'down' ? 1 : -1) * innerHeight * 0.5);
        return 'edge';
    }

    function press() {
        if (!cur || !cur.isConnected || !usable(cur)) {
            refresh();
            return 'reset';
        }
        cur.click();
        return 'pressed';
    }

    // Back: click the close button of an open pop-up. Returns true if it did.
    function back() {
        const close = candidates().find(el =>
            /close|dismiss|luk/i.test(el.getAttribute('aria-label') || '')
            || /^(close|×|✕)$/i.test((el.textContent || '').trim()));
        if (close) { close.click(); return true; }
        return false;
    }

    // Press the first usable button whose text or aria-label is t (any case).
    function clickText(t) {
        const want = String(t).trim().toLowerCase();
        const el = candidates().find(e =>
            (e.textContent || '').trim().toLowerCase() === want
            || (e.getAttribute('aria-label') || '').trim().toLowerCase() === want);
        if (!el) return false;
        setCur(el);
        el.click();
        return true;
    }

    // From a real keyboard: press the matching key of Wordle's keyboard,
    // or send the page a key event if it has none.
    function typeKey(k) {
        const alt = { Enter: ['↵', 'enter', 'Enter'], Backspace: ['←', 'backspace', 'Backspace'] }[k] || [k];
        for (const name of alt) {
            const btn = document.querySelector('[data-key="' + name + '"]');
            if (btn) { btn.click(); return 'clicked'; }
        }
        for (const type of ['keydown', 'keyup'])
            document.dispatchEvent(new KeyboardEvent(type, { key: k, bubbles: true }));
        return 'sent';
    }

    window.__tvnav = { move, press, back, refresh, typeKey, clickText };
})();`
}
