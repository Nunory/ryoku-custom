import QtQuick
import Quickshell.Io

Item {
    id: visualizer
    required property var root
    readonly property real barContentLeftInset: 6
    readonly property real barContentRightInset: 6
    readonly property int count: Math.max(4, Math.min(64, root.cavaBars))
    readonly property color tint: root.widgetContentColor("G20", root.widgetIconColor)
    property var levels: []
    property bool audioActive: false
    property bool restarting: false
    readonly property bool enabledForAudio: root.modCava && !restarting
    readonly property real configuredWidth: root.cavaWidth > 0 ? Math.max(44, Math.min(480, root.cavaWidth)) : Math.max(44, count * 3 + 12)
    implicitWidth: root.modCava && (!root.cavaHideIdle || audioActive) ? configuredWidth : 0
    implicitHeight: 28
    visible: implicitWidth > 0
    function reset() { levels = []; audioActive = false; idle.stop(); }
    function restart() { restarting = true; reset(); retry.restart(); }
    Connections {
        target: visualizer.root
        function onCavaBarsChanged() { visualizer.restart(); }
        // Audio capture uses PipeWire; no manual backend selection.
        function onCavaSensitivityChanged() { visualizer.restart(); }
        function onModCavaChanged() { if (!visualizer.root.modCava) visualizer.reset(); }
    }
    Timer { id: retry; interval: 600; onTriggered: visualizer.restarting = false }
    Timer { id: idle; interval: 1800; onTriggered: visualizer.audioActive = false }
    Timer {
        interval: 4000; repeat: true; running: visualizer.root.modCava
        onTriggered: if (!capture.running && !visualizer.restarting) visualizer.restart()
    }
    Process {
        id: capture
        running: visualizer.enabledForAudio
        command: ["bash", "-c",
            "mode=$1; case $mode in Auto) input='';; PipeWire) input=pipewire;; PulseAudio) input=pulse;; *) exit 2;; esac; " +
            "exec cava -p <(printf '[general]\\nbars = %s\\nframerate = 60\\nsensitivity = %s\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 1000\\nbar_delimiter = 59\\nframe_delimiter = 10\\nchannels = mono\\n' \"$2\" \"$3\"; if [ -n \"$input\" ]; then printf '[input]\\nmethod = %s\\nsource = auto\\n' \"$input\"; fi)",
            "cava-qsbar", "PipeWire", String(visualizer.count), String(visualizer.root.cavaSensitivity)]
        onExited: visualizer.reset()
        stderr: SplitParser { onRead: data => console.warn("[QS CAVA] " + data) }
        stdout: SplitParser {
            onRead: data => {
                if (!visualizer.enabledForAudio) return;
                const parts = String(data).trim().split(";").filter(v => v.trim() !== "");
                if (parts.length < 2 || parts.some(v => !/^\d+$/.test(v.trim()))) return;
                const next = [];
                let peak = 0;
                for (let i = 0; i < visualizer.count; i++) {
                    const n = Math.min(1, Math.max(0, Number(parts[Math.min(parts.length - 1, Math.floor(i * parts.length / visualizer.count))]) / 1000));
                    next.push(n); peak = Math.max(peak, n);
                }
                visualizer.levels = next;
                if (peak > 0.012) { visualizer.audioActive = true; idle.restart(); }
            }
        }
    }
    Canvas {
        id: graph
        anchors.centerIn: parent
        width: Math.max(1, parent.width - 12)
        height: 18
        renderStrategy: Canvas.Immediate
        function repaint() { requestPaint(); }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: visualizer
            function onLevelsChanged() { graph.repaint(); }
            function onTintChanged() { graph.repaint(); }
        }
        Connections {
            target: visualizer.root
            function onCavaAlignmentChanged() { graph.repaint(); }
            function onCavaWaveChanged() { graph.repaint(); }
        }
        onPaint: {
            const c = getContext("2d"); c.clearRect(0, 0, width, height);
            c.fillStyle = visualizer.tint;
            const n = visualizer.count, dx = width / n;
            const align = visualizer.root.cavaAlignment;
            const a = [], b = [];
            for (let i = 0; i < n; i++) {
                const h = Math.max(2, (visualizer.levels[i] || 0) * height);
                const y = align === "Topo" ? 0 : align === "Base" ? height - h : (height - h) / 2;
                if (!visualizer.root.cavaWave) c.fillRect(i * dx, y, Math.max(0.25, dx - Math.min(1, dx * 0.35)), h);
                a.push(y); b.push(y + h);
            }
            if (visualizer.root.cavaWave) {
                c.beginPath(); c.moveTo(0, a[0]);
                for (let i = 1; i < n; i++) c.quadraticCurveTo((i - 0.5) * dx, a[i - 1], i * dx, (a[i - 1] + a[i]) / 2);
                c.lineTo(width, a[n - 1]); c.lineTo(width, b[n - 1]);
                for (let i = n - 1; i > 0; i--) c.quadraticCurveTo((i + 0.5) * dx, b[i], i * dx, (b[i] + b[i - 1]) / 2);
                c.lineTo(0, b[0]); c.closePath(); c.fill();
            }
        }
    }
}
