import QtQuick
import Quickshell
import shell.services

// RYOKU: shared brightness v1
Item {
    id: backend
    width: 0
    height: 0
    property var screen: null
    property bool active: false
    property bool registered: false
    readonly property string outputName: screen && screen.name ? String(screen.name) : ""
    readonly property bool internalOutput: /eDP|LVDS|DSI/i.test(outputName)
    readonly property string bus: {
        const monitors = Devices.ddcMonitors || [];
        for (let i = 0; i < monitors.length; ++i)
            if (String(monitors[i].label).toLowerCase() === outputName.toLowerCase())
                return String(monitors[i].bus);
        // A single external monitor with an unlabelled bus is unambiguous.
        if (!internalOutput && monitors.length === 1
                && (outputName === "" || Quickshell.screens.filter(candidate => !/eDP|LVDS|DSI/i.test(String(candidate.name))).length === 1))
            return String(monitors[0].bus);
        return "";
    }
    readonly property bool usesInternal: bus === "" && (internalOutput || outputName === "")
    readonly property int percent: bus !== "" ?
        (Devices.ddcLevels[bus] === undefined ? -1 : Number(Devices.ddcLevels[bus])) :
        (usesInternal ? Devices.backlightPct : -1)
    readonly property bool available: percent >= 0 && percent <= 100
    readonly property bool pending: !Devices.displaysProbed || (bus !== "" && !Devices.ddcSettled[bus] && !available)

    function sync() {
        if (active && !registered) {
            registered = true;
            Devices.startProbes(backend);
            refresh();
        } else if (!active && registered) {
            registered = false;
            Devices.stopProbes(backend);
        }
    }
    function refresh() {
        if (!active) return;
        if (bus !== "") {
            // Do not enqueue another read during a write, or while a read is running.
            if (!Devices.ddcBusy) Devices.readBrightness(bus);
        } else if (usesInternal) Devices.readBacklight();
    }
    function setPercent(value) {
        if (!available) return;
        const level = Math.max(bus !== "" ? 5 : 1, Math.min(100, Math.round(value)));
        if (bus !== "") Devices.setBrightness(bus, level);
        else Devices.setBacklight(level);
    }
    function step(up) {
        if (available) setPercent(percent + (up ? 5 : -5));
    }
    onActiveChanged: sync()
    onBusChanged: if (active && bus !== "") Devices.readBrightness(bus)
    Component.onCompleted: sync()
    Component.onDestruction: if (registered) Devices.stopProbes(backend)
    // No repeated DDC scanning. The native service caches the monitor list.
    // Slow reads keep the visible value current without continuous I2C traffic.
    Timer {
        interval: backend.bus !== "" ? 60000 : 5000
        running: backend.active && (backend.bus !== "" || backend.usesInternal)
        repeat: true
        onTriggered: backend.refresh()
    }
}
