import QtQuick
Item {
    readonly property bool active: false
    visible: false
    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    property color tintColor: "transparent"
    property real tintAmount: 0
    property real tintStrength: 1
    property real press: 0
    property real pulse: 0
    property real shadow: 0
    property bool allowed: false
}
