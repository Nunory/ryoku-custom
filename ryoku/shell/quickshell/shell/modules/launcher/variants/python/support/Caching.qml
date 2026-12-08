pragma Singleton
import QtQuick
import Quickshell
QtObject {
    readonly property string qsDir: Qt.resolvedUrl("..").toString()
    function getCacheDir(widgetName) {
        const home = Quickshell.env("HOME");
        const cache = Quickshell.env("XDG_CACHE_HOME") || home + "/.cache";
        const dir = cache + "/ryoku/python/" + widgetName;
        Quickshell.execDetached(["mkdir", "-p", dir]);
        return dir;
    }
}
