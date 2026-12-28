import QtQuick
QtObject {
    enum Cookies { NoPersistentCookies, AllowPersistentCookies, ForcePersistentCookies }
    property string storageName
    property bool offTheRecord
    property int persistentCookiesPolicy
    property string httpUserAgent
    property var extensionManager: null
}
