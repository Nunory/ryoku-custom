pragma Singleton
import QtQuick
import Ryoku.Ui.Singletons as Ui
QtObject {
    signal languageChanged()
    readonly property bool rtl: Qt.application.layoutDirection === Qt.RightToLeft
    readonly property int layoutDirection: rtl ? Qt.RightToLeft : Qt.LeftToRight
    readonly property int textAlignment: rtl ? Text.AlignRight : Text.AlignLeft
    function t(key, arg) {
        const labels = {
            "applauncher.tab_applications": "Applications",
            "applauncher.tab_files": "Files",
            "applauncher.placeholder_files": "Search files or enter path...",
            "applauncher.placeholder": "Start with > for a command...",
            "applauncher.command_run": "Execute command",
            "applauncher.command_hint": "Type a command to execute",
            "applauncher.calc_result": "Calculation result (Enter to copy)"
        };
        const label = Ui.I18n.tr(labels[key] || (typeof arg === "string" ? arg : key));
        return arg && typeof arg === "object" && arg.cmd ? label + ": " + arg.cmd : label;
    }
}
