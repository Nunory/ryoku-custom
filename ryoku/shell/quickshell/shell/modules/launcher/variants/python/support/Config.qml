pragma Singleton
import QtQuick
import shell.services as Shell
QtObject {
    signal settingsLoaded()
    readonly property var rawSettings: ({
        launcher: ({ terminalCommand: "kitty -e", smartRanking: true }),
        bar: ({
            position: Shell.Config.qsbar?.barPosition || "top",
            height: Math.round(33 * (Number(Shell.Config.qsbar?.barScale) || 1)),
            style: Shell.Config.qsbar?.barShellStyle === "full" ? "solid" : "modular",
            autohide: Shell.Config.qsbar?.barAutoHide === true,
            opacity: 1
        })
    })
    function getSetting(key, fallback) { return rawSettings[key] ?? fallback }
}
