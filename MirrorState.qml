import QtQuick

pragma Singleton

QtObject {
    id: root

    property var activeMirrors: ({})
    property bool hasActiveMirrors: Object.keys(activeMirrors).length > 0
    property int activeMirrorCount: Object.keys(activeMirrors).length

    signal mirrorsChanged()

    onActiveMirrorsChanged: {
        console.log("MirrorState: activeMirrors changed, count:", Object.keys(activeMirrors).length)
        mirrorsChanged()
    }
}
