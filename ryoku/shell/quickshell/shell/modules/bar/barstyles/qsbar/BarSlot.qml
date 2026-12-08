// ─────────────────────────────────────────────────────────────────────────────
// V2 BarSlot - V1's complete widget/panel behavior on one selectable bar shell.
// The surface spans the full output width at a compact 33px visible height;
// a single screen-facing border and shadow replace the rounded section islands.
// ─────────────────────────────────────────────────────────────────────────────
import QtQuick
import Ryoku.Ui.Singletons
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "modules"
import shell.services as Svc
import Ryoku.PluginKit
import shell.modules.stage.frame

PanelWindow {
    id: barSlot
    required property var root
    readonly property string screenName: barSlot.screen ? barSlot.screen.name : ""
    // islands renders as separate per-region pills but uses the full-width
    // spread layout (rows anchored to the edges), so it is NOT a compact shell.
    readonly property bool islandsShell: barSlot.root.barShellStyle === "islands"
    readonly property bool compactShell: barSlot.root.barShellStyle !== "full"
        && !barSlot.islandsShell
    // Islands: each populated region gets a pill this many px wider than its
    // widget row on each side; the reactor gap channels inset by the same amount
    // so the stream stays strictly in the desktop gaps between pills.
    readonly property int islandsPad: 8
    readonly property int shellOuterMargin: 5
    readonly property int shellRadius: barSlot.root.barShellStyle === "dock"
        ? 8
        : barSlot.root.barShellStyle === "notch" ? 0 : barSlot.root.barCornerRadius
    // The Notch is a content-width lobe flowing directly out of the screen edge.
    // One continuous cubic per side creates the soft diagonal run-out without
    // a neck, step or frame around the rest of the output.
    readonly property int notchFrameRadius: barSlot.root.v2NotchFrameRadius
    readonly property int notchShoulderWidth: notchFrameRadius
    readonly property int notchBodyRadius: 9
    readonly property real notchCurveKappa: 0.55228475
    readonly property int shellVisibleHeight: barSlot.root.v2BarHeight
    // Side gaps shrink the span before the shell is sized, so a fitted form
    // never reaches into the reserved edge strips.
    readonly property int gapLeft: barSlot.root.barGapLeft
    readonly property int gapRight: barSlot.root.barGapRight
    readonly property int gapLead: barSlot.root.barGapLead
    readonly property real shellSpan: Math.max(1, barSlot.width - gapLeft - gapRight)
    readonly property real shellTargetWidth: compactShell
        ? Math.max(80,
            Math.min(shellSpan - 2 * shellOuterMargin,
                island.fitNaturalWidth))
        : shellSpan

    color: "transparent"
    // ALWAYS screen-tall → window never resizes → NO compositor resize animation.
    // Reserve the visible bar strip; the mask limits the INPUT region to the bar
    // strip when locked (clicks below pass through), full screen when unlocked (drag).
    // anchored to left+right always; top OR bottom by barPosition (exclusiveZone
    // reserves space on whichever edge is anchored → no extra logic needed)
    anchors {
        left: true; right: true
        top:    barSlot.root.barPosition === "top"
        bottom: barSlot.root.barPosition === "bottom"
    }
    implicitHeight: frameLayer.extent
    exclusionMode: ExclusionMode.Normal
    // Same reservation for every shell style, widened by the gaps so a client
    // never slides behind the bar.
    exclusiveZone: barSlot.root.barAutoHide ? 0
        : (barSlot.gapLead + barSlot.root.v2BarHeight
           + barSlot.root.barGapTrail + 3)
    // The input region is the bar strip. Auto-hide widens it to the full edge
    // (so a hover anywhere reveals, including the gaps between islands) and
    // shrinks it to a thin trigger while hidden; the lead gap otherwise stays
    // clickable so slamming the pointer at the edge never hits the window behind.
    mask: Region {
        x: Math.round(barSlot.framedInputRect.x)
        y: Math.round(barSlot.framedInputRect.y)
        width: Math.round(barSlot.framedInputRect.width)
        height: Math.round(barSlot.framedInputRect.height)
    }
    // grab keyboard while unlocked so ESC can exit
    WlrLayershell.keyboardFocus: barSlot.root.barUnlocked ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // This window is already output-sized. The layer therefore keeps its
    // extent, but moves the bar body and its input strip with the Stage card.
    StageFramedLayer {
        id: frameLayer
        interactive: false
        screenName: barSlot.screenName
        edge: barSlot.root.barPosition
        restThickness: barSlot.screen?.height ?? 1440
        screenWidth: barSlot.screen?.width ?? 1920
        screenHeight: barSlot.screen?.height ?? 1440
    }


    // ── auto-hide reveal state ──
    property bool hovering: false
    // Shown when auto-hide is off, the pointer is on the reveal strip, a bar
    // popup is open, or the layout is unlocked for editing.
    readonly property bool barShown: frameLayer.framed
        || !barSlot.root.barAutoHide || barSlot.hovering
        || barSlot.root.barUnlocked || barSlot.root.anyPopupVisible
    readonly property int revealBand: barSlot.shellVisibleHeight + barSlot.gapLead
    readonly property int revealTriggerPx: 5
    readonly property int maskDepth: barSlot.root.barAutoHide
        ? (barSlot.barShown ? barSlot.revealBand : barSlot.revealTriggerPx)
        : barSlot.revealBand
    readonly property rect framedInputRect: frameLayer.maskRect(
        (barSlot.root.barUnlocked || barSlot.root.barAutoHide)
            ? 0 : Math.round(continuousBarSurface.x),
        barSlot.root.barUnlocked ? 0
            : (barSlot.root.barPosition === "bottom"
                ? barSlot.height - barSlot.maskDepth : 0),
        (barSlot.root.barUnlocked || barSlot.root.barAutoHide)
            ? barSlot.width : Math.round(continuousBarSurface.width),
        barSlot.root.barUnlocked ? barSlot.height : barSlot.maskDepth)
    // The visible layers slide this far past the anchored edge when hidden.
    readonly property real hideDistance: barSlot.revealBand + 8
    property real hideShift: barSlot.barShown ? 0
        : (barSlot.root.barPosition === "bottom" ? barSlot.hideDistance : -barSlot.hideDistance)
    // Slow and smooth reveal/conceal.
    Behavior on hideShift { NumberAnimation { duration: 500; easing.type: Easing.InOutCubic } }
    HoverHandler {
        enabled: barSlot.root.barAutoHide
        onHoveredChanged: {
            if (hovered) { revealCloseTimer.stop(); barSlot.hovering = true }
            else revealCloseTimer.restart()
        }
    }
    Timer { id: revealCloseTimer; interval: 320; onTriggered: barSlot.hovering = false }

    HoverHandler {
        onHoveredChanged: if (hovered && !barSlot.root.anyPopupVisible) barSlot.root.activatePopupScreen(barSlot.screen)
    }

    // keep Hyprland awake while the idle-inhibitor toggle is on (carried over
    // from the legacy single-bar implementation)
    IdleInhibitor { window: barSlot; enabled: barSlot.root.idleInhibited }

    // if unlock ends mid-drag (ESC / ipc lock / click backdrop), kill the drag so the
    // ghost doesn't stay frozen + the source widget doesn't stay dimmed
    Connections {
        target: barSlot.root
        function onBarUnlockedChanged() {
            if (!barSlot.root.barUnlocked) {
                barSlot.selectedFreeGid = ""
                if (barSlot.dragging) barSlot.cancelDrag()
            }
        }
    }

    readonly property color accent: barSlot.root.seal

    // One uninterrupted surface across the output. On the default top edge the
    // border is literally the bottom border requested for V2; the optional V1
    // bottom placement mirrors it so the shadow still opens toward the desktop.
    Rectangle {
        id: continuousBarSurface
        parent: frameLayer.rest
        transform: Translate { y: barSlot.hideShift }
        x: barSlot.compactShell
            ? Math.round(barSlot.gapLeft + (barSlot.shellSpan - width) / 2)
            : barSlot.gapLeft
        y: barSlot.root.barPosition === "bottom"
            ? barSlot.height - height - barSlot.gapLead
            : barSlot.gapLead
        width: barSlot.shellTargetWidth
        height: barSlot.shellVisibleHeight
        radius: barSlot.shellRadius
        color: "transparent"
        z: 0

        // A corner stays square only where it sits in a screen corner, with both
        // of its edges flush against the output. A gap lifts or insets the shell,
        // so a gapped bar rounds like any floating slab: that is why `full`, which
        // spans the whole edge, only answers the Corners control once it is given
        // a gap. A flush edge-to-edge bar has no visible corners and stays square.
        readonly property bool shellFloats: barSlot.compactShell
            || barSlot.gapLead > 0
            || (barSlot.gapLeft > 0 && barSlot.gapRight > 0)
        // the edge the bar is anchored to; rounds only once lifted off it.
        readonly property real anchoredCornerRadius:
            !shellFloats ? 0
            : barSlot.root.barShellStyle === "fit" || barSlot.gapLead > 0 ? radius : 0
        readonly property real desktopCornerRadius: shellFloats ? radius : 0
        readonly property real topCornerRadius: barSlot.root.barPosition === "bottom"
            ? desktopCornerRadius : anchoredCornerRadius
        readonly property real bottomCornerRadius: barSlot.root.barPosition === "top"
            ? desktopCornerRadius : anchoredCornerRadius
        readonly property real insetProgress: edgeBorder.curvedInsetRendering
            ? edgeBorder.curvedInsetReveal
            : 0
        readonly property real insetCenter: edgeBorder.curvedInsetRendering
            ? edgeBorder.curvedInsetPixel
            : width / 2
        readonly property real insetHalfWidth: 7 * insetProgress
        readonly property real insetTangentControl: 4.25 * insetProgress
        readonly property real insetTipControl: 2 * insetProgress
        readonly property real insetDepth: 5 * insetProgress

        RectangularShadow {
            anchors.fill: parent
            visible: barSlot.root.barShellStyle !== "notch" && !barSlot.islandsShell
            radius: continuousBarSurface.radius
            blur: barSlot.root.barShellShadowBlur
            spread: 0
            offset: Qt.vector2d(0, (barSlot.root.barPosition === "bottom" ? -1 : 1) * barSlot.root.barShellShadowOffset)
            color: barSlot.root.barShellShadow
            z: -1
        }

        // The panel indentation is part of the filled silhouette, not merely a
        // border drawn over a rectangle. This keeps its interior genuinely cut
        // out and mirrors the same negative-space geometry at the bottom edge.
        Shape {
            id: topSurfaceFill
            visible: barSlot.root.barPosition === "top"
                && barSlot.root.barShellStyle !== "notch" && !barSlot.islandsShell
            anchors.fill: parent
            antialiasing: true
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: "transparent"
                fillColor: barSlot.root.barBg
                startX: continuousBarSurface.topCornerRadius
                startY: 0
                PathLine { x: topSurfaceFill.width - continuousBarSurface.topCornerRadius; y: 0 }
                PathQuad {
                    x: topSurfaceFill.width; y: continuousBarSurface.topCornerRadius
                    controlX: topSurfaceFill.width; controlY: 0
                }
                PathLine {
                    x: topSurfaceFill.width
                    y: topSurfaceFill.height - continuousBarSurface.bottomCornerRadius
                }
                PathQuad {
                    x: topSurfaceFill.width - continuousBarSurface.bottomCornerRadius
                    y: topSurfaceFill.height
                    controlX: topSurfaceFill.width; controlY: topSurfaceFill.height
                }
                PathLine {
                    x: continuousBarSurface.insetCenter + continuousBarSurface.insetHalfWidth
                    y: topSurfaceFill.height
                }
                PathCubic {
                    x: continuousBarSurface.insetCenter
                    y: topSurfaceFill.height - continuousBarSurface.insetDepth
                    control1X: continuousBarSurface.insetCenter + continuousBarSurface.insetTangentControl
                    control1Y: topSurfaceFill.height
                    control2X: continuousBarSurface.insetCenter + continuousBarSurface.insetTipControl
                    control2Y: topSurfaceFill.height - continuousBarSurface.insetDepth
                }
                PathCubic {
                    x: continuousBarSurface.insetCenter - continuousBarSurface.insetHalfWidth
                    y: topSurfaceFill.height
                    control1X: continuousBarSurface.insetCenter - continuousBarSurface.insetTipControl
                    control1Y: topSurfaceFill.height - continuousBarSurface.insetDepth
                    control2X: continuousBarSurface.insetCenter - continuousBarSurface.insetTangentControl
                    control2Y: topSurfaceFill.height
                }
                PathLine { x: continuousBarSurface.bottomCornerRadius; y: topSurfaceFill.height }
                PathQuad {
                    x: 0; y: topSurfaceFill.height - continuousBarSurface.bottomCornerRadius
                    controlX: 0; controlY: topSurfaceFill.height
                }
                PathLine { x: 0; y: continuousBarSurface.topCornerRadius }
                PathQuad {
                    x: continuousBarSurface.topCornerRadius; y: 0
                    controlX: 0; controlY: 0
                }
            }
        }

        Shape {
            id: bottomSurfaceFill
            visible: barSlot.root.barPosition === "bottom"
                && barSlot.root.barShellStyle !== "notch" && !barSlot.islandsShell
            anchors.fill: parent
            antialiasing: true
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: "transparent"
                fillColor: barSlot.root.barBg
                startX: continuousBarSurface.topCornerRadius
                startY: 0
                PathLine {
                    x: continuousBarSurface.insetCenter - continuousBarSurface.insetHalfWidth
                    y: 0
                }
                PathCubic {
                    x: continuousBarSurface.insetCenter
                    y: continuousBarSurface.insetDepth
                    control1X: continuousBarSurface.insetCenter - continuousBarSurface.insetTangentControl
                    control1Y: 0
                    control2X: continuousBarSurface.insetCenter - continuousBarSurface.insetTipControl
                    control2Y: continuousBarSurface.insetDepth
                }
                PathCubic {
                    x: continuousBarSurface.insetCenter + continuousBarSurface.insetHalfWidth
                    y: 0
                    control1X: continuousBarSurface.insetCenter + continuousBarSurface.insetTipControl
                    control1Y: continuousBarSurface.insetDepth
                    control2X: continuousBarSurface.insetCenter + continuousBarSurface.insetTangentControl
                    control2Y: 0
                }
                PathLine { x: bottomSurfaceFill.width - continuousBarSurface.topCornerRadius; y: 0 }
                PathQuad {
                    x: bottomSurfaceFill.width; y: continuousBarSurface.topCornerRadius
                    controlX: bottomSurfaceFill.width; controlY: 0
                }
                PathLine {
                    x: bottomSurfaceFill.width
                    y: bottomSurfaceFill.height - continuousBarSurface.bottomCornerRadius
                }
                PathQuad {
                    x: bottomSurfaceFill.width - continuousBarSurface.bottomCornerRadius
                    y: bottomSurfaceFill.height
                    controlX: bottomSurfaceFill.width; controlY: bottomSurfaceFill.height
                }
                PathLine { x: continuousBarSurface.bottomCornerRadius; y: bottomSurfaceFill.height }
                PathQuad {
                    x: 0; y: bottomSurfaceFill.height - continuousBarSurface.bottomCornerRadius
                    controlX: 0; controlY: bottomSurfaceFill.height
                }
                PathLine { x: 0; y: continuousBarSurface.topCornerRadius }
                PathQuad {
                    x: continuousBarSurface.topCornerRadius; y: 0
                    controlX: 0; controlY: 0
                }
            }
        }

        // NOTCH / TOP: the screen edge flows diagonally into the lobe in one run.
        Shape {
            id: notchSurfaceFillTop
            visible: barSlot.root.barShellStyle === "notch"
                && barSlot.root.barPosition === "top"
            x: -continuousBarSurface.x
            y: 0
            width: barSlot.width
            height: barSlot.root.v2BarHeight
            antialiasing: true
            preferredRendererType: Shape.CurveRenderer

            readonly property real bodyLeft: continuousBarSurface.x
            readonly property real bodyRight:
                continuousBarSurface.x + continuousBarSurface.width
            readonly property real insetCenter:
                continuousBarSurface.x + continuousBarSurface.insetCenter

            ShapePath {
                strokeColor: "transparent"
                fillColor: barSlot.root.barBg
                startX: notchSurfaceFillTop.bodyLeft - barSlot.notchShoulderWidth
                startY: 0
                PathLine {
                    x: notchSurfaceFillTop.bodyRight + barSlot.notchShoulderWidth
                    y: 0
                }
                PathCubic {
                    x: notchSurfaceFillTop.bodyRight - barSlot.notchBodyRadius
                    y: notchSurfaceFillTop.height
                    control1X: notchSurfaceFillTop.bodyRight
                        + (1 - barSlot.notchCurveKappa) * barSlot.notchShoulderWidth
                    control1Y: 0
                    control2X: notchSurfaceFillTop.bodyRight
                        + (1 - barSlot.notchCurveKappa) * barSlot.notchBodyRadius
                    control2Y: notchSurfaceFillTop.height
                }
                PathLine {
                    x: notchSurfaceFillTop.insetCenter
                        + continuousBarSurface.insetHalfWidth
                    y: notchSurfaceFillTop.height
                }
                PathCubic {
                    x: notchSurfaceFillTop.insetCenter
                    y: notchSurfaceFillTop.height - continuousBarSurface.insetDepth
                    control1X: notchSurfaceFillTop.insetCenter
                        + continuousBarSurface.insetTangentControl
                    control1Y: notchSurfaceFillTop.height
                    control2X: notchSurfaceFillTop.insetCenter
                        + continuousBarSurface.insetTipControl
                    control2Y: notchSurfaceFillTop.height
                        - continuousBarSurface.insetDepth
                }
                PathCubic {
                    x: notchSurfaceFillTop.insetCenter
                        - continuousBarSurface.insetHalfWidth
                    y: notchSurfaceFillTop.height
                    control1X: notchSurfaceFillTop.insetCenter
                        - continuousBarSurface.insetTipControl
                    control1Y: notchSurfaceFillTop.height
                        - continuousBarSurface.insetDepth
                    control2X: notchSurfaceFillTop.insetCenter
                        - continuousBarSurface.insetTangentControl
                    control2Y: notchSurfaceFillTop.height
                }
                PathLine {
                    x: notchSurfaceFillTop.bodyLeft + barSlot.notchBodyRadius
                    y: notchSurfaceFillTop.height
                }
                PathCubic {
                    x: notchSurfaceFillTop.bodyLeft - barSlot.notchShoulderWidth
                    y: 0
                    control1X: notchSurfaceFillTop.bodyLeft
                        - (1 - barSlot.notchCurveKappa) * barSlot.notchBodyRadius
                    control1Y: notchSurfaceFillTop.height
                    control2X: notchSurfaceFillTop.bodyLeft
                        - (1 - barSlot.notchCurveKappa) * barSlot.notchShoulderWidth
                    control2Y: 0
                }
            }
        }

        // NOTCH / BOTTOM: exact vertical mirror of the same silhouette.
        Shape {
            id: notchSurfaceFillBottom
            visible: barSlot.root.barShellStyle === "notch"
                && barSlot.root.barPosition === "bottom"
            x: -continuousBarSurface.x
            y: 0
            width: barSlot.width
            height: barSlot.root.v2BarHeight
            antialiasing: true
            preferredRendererType: Shape.CurveRenderer

            readonly property real bodyLeft: continuousBarSurface.x
            readonly property real bodyRight:
                continuousBarSurface.x + continuousBarSurface.width
            readonly property real insetCenter:
                continuousBarSurface.x + continuousBarSurface.insetCenter

            ShapePath {
                strokeColor: "transparent"
                fillColor: barSlot.root.barBg
                startX: notchSurfaceFillBottom.bodyLeft - barSlot.notchShoulderWidth
                startY: notchSurfaceFillBottom.height
                PathLine {
                    x: notchSurfaceFillBottom.bodyRight + barSlot.notchShoulderWidth
                    y: notchSurfaceFillBottom.height
                }
                PathCubic {
                    x: notchSurfaceFillBottom.bodyRight - barSlot.notchBodyRadius
                    y: 0
                    control1X: notchSurfaceFillBottom.bodyRight
                        + (1 - barSlot.notchCurveKappa) * barSlot.notchShoulderWidth
                    control1Y: notchSurfaceFillBottom.height
                    control2X: notchSurfaceFillBottom.bodyRight
                        + (1 - barSlot.notchCurveKappa) * barSlot.notchBodyRadius
                    control2Y: 0
                }
                PathLine {
                    x: notchSurfaceFillBottom.insetCenter
                        + continuousBarSurface.insetHalfWidth
                    y: 0
                }
                PathCubic {
                    x: notchSurfaceFillBottom.insetCenter
                    y: continuousBarSurface.insetDepth
                    control1X: notchSurfaceFillBottom.insetCenter
                        + continuousBarSurface.insetTangentControl
                    control1Y: 0
                    control2X: notchSurfaceFillBottom.insetCenter
                        + continuousBarSurface.insetTipControl
                    control2Y: continuousBarSurface.insetDepth
                }
                PathCubic {
                    x: notchSurfaceFillBottom.insetCenter
                        - continuousBarSurface.insetHalfWidth
                    y: 0
                    control1X: notchSurfaceFillBottom.insetCenter
                        - continuousBarSurface.insetTipControl
                    control1Y: continuousBarSurface.insetDepth
                    control2X: notchSurfaceFillBottom.insetCenter
                        - continuousBarSurface.insetTangentControl
                    control2Y: 0
                }
                PathLine {
                    x: notchSurfaceFillBottom.bodyLeft + barSlot.notchBodyRadius
                    y: 0
                }
                PathCubic {
                    x: notchSurfaceFillBottom.bodyLeft - barSlot.notchShoulderWidth
                    y: notchSurfaceFillBottom.height
                    control1X: notchSurfaceFillBottom.bodyLeft
                        - (1 - barSlot.notchCurveKappa) * barSlot.notchBodyRadius
                    control1Y: 0
                    control2X: notchSurfaceFillBottom.bodyLeft
                        - (1 - barSlot.notchCurveKappa) * barSlot.notchShoulderWidth
                    control2Y: notchSurfaceFillBottom.height
                }
            }
        }

        // Fit receives a complete rounded perimeter except for the active
        // desktop-facing edge, which edgeBorder owns so its animated panel
        // indentation remains one continuous antialiased path. Dock is attached
        // squarely; Notch traces its short neck and softly sloped shoulders.
        Shape {
            id: compactOuterFrame
            x: barSlot.root.barShellStyle === "notch" ? -continuousBarSurface.x : 0
            y: 0
            width: parent.width + (barSlot.root.barShellStyle === "notch"
                ? barSlot.width - parent.width : 0)
            height: parent.height
            visible: barSlot.compactShell && barSlot.root.barBorderEnabled
            antialiasing: true
            preferredRendererType: Shape.CurveRenderer
            z: 2

            readonly property real r: continuousBarSurface.radius
            readonly property real w: width
            readonly property real h: height
            readonly property real notchBodyLeft: continuousBarSurface.x
            readonly property real notchBodyRight:
                continuousBarSurface.x + continuousBarSurface.width

            // FIT / TOP: bottom horizontal edge is rendered by edgeBorder.
            ShapePath {
                strokeColor: barSlot.root.barShellStyle === "fit"
                    && barSlot.root.barPosition === "top"
                    ? barSlot.root.v2BarBorder : "transparent"
                strokeWidth: 1
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                joinStyle: ShapePath.RoundJoin
                startX: compactOuterFrame.r
                startY: compactOuterFrame.h - 0.5
                PathQuad { x: 0.5; y: compactOuterFrame.h - compactOuterFrame.r; controlX: 0.5; controlY: compactOuterFrame.h - 0.5 }
                PathLine { x: 0.5; y: compactOuterFrame.r }
                PathQuad { x: compactOuterFrame.r; y: 0.5; controlX: 0.5; controlY: 0.5 }
                PathLine { x: compactOuterFrame.w - compactOuterFrame.r; y: 0.5 }
                PathQuad { x: compactOuterFrame.w - 0.5; y: compactOuterFrame.r; controlX: compactOuterFrame.w - 0.5; controlY: 0.5 }
                PathLine { x: compactOuterFrame.w - 0.5; y: compactOuterFrame.h - compactOuterFrame.r }
                PathQuad { x: compactOuterFrame.w - compactOuterFrame.r; y: compactOuterFrame.h - 0.5; controlX: compactOuterFrame.w - 0.5; controlY: compactOuterFrame.h - 0.5 }
            }

            // FIT / BOTTOM: top horizontal edge is rendered by edgeBorder.
            ShapePath {
                strokeColor: barSlot.root.barShellStyle === "fit"
                    && barSlot.root.barPosition === "bottom"
                    ? barSlot.root.v2BarBorder : "transparent"
                strokeWidth: 1
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                joinStyle: ShapePath.RoundJoin
                startX: compactOuterFrame.r
                startY: 0.5
                PathQuad { x: 0.5; y: compactOuterFrame.r; controlX: 0.5; controlY: 0.5 }
                PathLine { x: 0.5; y: compactOuterFrame.h - compactOuterFrame.r }
                PathQuad { x: compactOuterFrame.r; y: compactOuterFrame.h - 0.5; controlX: 0.5; controlY: compactOuterFrame.h - 0.5 }
                PathLine { x: compactOuterFrame.w - compactOuterFrame.r; y: compactOuterFrame.h - 0.5 }
                PathQuad { x: compactOuterFrame.w - 0.5; y: compactOuterFrame.h - compactOuterFrame.r; controlX: compactOuterFrame.w - 0.5; controlY: compactOuterFrame.h - 0.5 }
                PathLine { x: compactOuterFrame.w - 0.5; y: compactOuterFrame.r }
                PathQuad { x: compactOuterFrame.w - compactOuterFrame.r; y: 0.5; controlX: compactOuterFrame.w - 0.5; controlY: 0.5 }
            }

            // DOCK / TOP: square at the screen, rounded toward the desktop.
            ShapePath {
                strokeColor: barSlot.root.barShellStyle === "dock"
                    && barSlot.root.barPosition === "top"
                    ? barSlot.root.v2BarBorder : "transparent"
                strokeWidth: 1; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                startX: 0.5; startY: 0
                PathLine { x: 0.5; y: compactOuterFrame.h - compactOuterFrame.r }
                PathQuad { x: compactOuterFrame.r; y: compactOuterFrame.h - 0.5; controlX: 0.5; controlY: compactOuterFrame.h - 0.5 }
            }
            ShapePath {
                strokeColor: barSlot.root.barShellStyle === "dock"
                    && barSlot.root.barPosition === "top"
                    ? barSlot.root.v2BarBorder : "transparent"
                strokeWidth: 1; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                startX: compactOuterFrame.w - 0.5; startY: 0
                PathLine { x: compactOuterFrame.w - 0.5; y: compactOuterFrame.h - compactOuterFrame.r }
                PathQuad { x: compactOuterFrame.w - compactOuterFrame.r; y: compactOuterFrame.h - 0.5; controlX: compactOuterFrame.w - 0.5; controlY: compactOuterFrame.h - 0.5 }
            }

            // DOCK / BOTTOM: mirrored attached edge.
            ShapePath {
                strokeColor: barSlot.root.barShellStyle === "dock"
                    && barSlot.root.barPosition === "bottom"
                    ? barSlot.root.v2BarBorder : "transparent"
                strokeWidth: 1; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                startX: 0.5; startY: compactOuterFrame.h
                PathLine { x: 0.5; y: compactOuterFrame.r }
                PathQuad { x: compactOuterFrame.r; y: 0.5; controlX: 0.5; controlY: 0.5 }
            }
            ShapePath {
                strokeColor: barSlot.root.barShellStyle === "dock"
                    && barSlot.root.barPosition === "bottom"
                    ? barSlot.root.v2BarBorder : "transparent"
                strokeWidth: 1; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                startX: compactOuterFrame.w - 0.5; startY: compactOuterFrame.h
                PathLine { x: compactOuterFrame.w - 0.5; y: compactOuterFrame.r }
                PathQuad { x: compactOuterFrame.w - compactOuterFrame.r; y: 0.5; controlX: compactOuterFrame.w - 0.5; controlY: 0.5 }
            }

            // NOTCH / TOP: the border follows the same single fused silhouette.
            ShapePath {
                strokeColor: barSlot.root.barShellStyle === "notch"
                    && barSlot.root.barPosition === "top"
                    ? barSlot.root.v2BarBorder : "transparent"
                strokeWidth: 1; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                startX: compactOuterFrame.notchBodyLeft - barSlot.notchShoulderWidth
                startY: 0.5
                PathCubic {
                    x: compactOuterFrame.notchBodyLeft + barSlot.notchBodyRadius
                    y: compactOuterFrame.h - 0.5
                    control1X: compactOuterFrame.notchBodyLeft
                        - (1 - barSlot.notchCurveKappa) * barSlot.notchShoulderWidth
                    control1Y: 0.5
                    control2X: compactOuterFrame.notchBodyLeft
                        - (1 - barSlot.notchCurveKappa) * barSlot.notchBodyRadius
                    control2Y: compactOuterFrame.h - 0.5
                }
            }
            ShapePath {
                strokeColor: barSlot.root.barShellStyle === "notch"
                    && barSlot.root.barPosition === "top"
                    ? barSlot.root.v2BarBorder : "transparent"
                strokeWidth: 1; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                startX: compactOuterFrame.notchBodyRight + barSlot.notchShoulderWidth
                startY: 0.5
                PathCubic {
                    x: compactOuterFrame.notchBodyRight - barSlot.notchBodyRadius
                    y: compactOuterFrame.h - 0.5
                    control1X: compactOuterFrame.notchBodyRight
                        + (1 - barSlot.notchCurveKappa) * barSlot.notchShoulderWidth
                    control1Y: 0.5
                    control2X: compactOuterFrame.notchBodyRight
                        + (1 - barSlot.notchCurveKappa) * barSlot.notchBodyRadius
                    control2Y: compactOuterFrame.h - 0.5
                }
            }

            // NOTCH / BOTTOM: exact vertical mirror.
            ShapePath {
                strokeColor: barSlot.root.barShellStyle === "notch"
                    && barSlot.root.barPosition === "bottom"
                    ? barSlot.root.v2BarBorder : "transparent"
                strokeWidth: 1; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                startX: compactOuterFrame.notchBodyLeft - barSlot.notchShoulderWidth
                startY: compactOuterFrame.h - 0.5
                PathCubic {
                    x: compactOuterFrame.notchBodyLeft + barSlot.notchBodyRadius
                    y: 0.5
                    control1X: compactOuterFrame.notchBodyLeft
                        - (1 - barSlot.notchCurveKappa) * barSlot.notchShoulderWidth
                    control1Y: compactOuterFrame.h - 0.5
                    control2X: compactOuterFrame.notchBodyLeft
                        - (1 - barSlot.notchCurveKappa) * barSlot.notchBodyRadius
                    control2Y: 0.5
                }
            }
            ShapePath {
                strokeColor: barSlot.root.barShellStyle === "notch"
                    && barSlot.root.barPosition === "bottom"
                    ? barSlot.root.v2BarBorder : "transparent"
                strokeWidth: 1; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                startX: compactOuterFrame.notchBodyRight + barSlot.notchShoulderWidth
                startY: compactOuterFrame.h - 0.5
                PathCubic {
                    x: compactOuterFrame.notchBodyRight - barSlot.notchBodyRadius
                    y: 0.5
                    control1X: compactOuterFrame.notchBodyRight
                        + (1 - barSlot.notchCurveKappa) * barSlot.notchShoulderWidth
                    control1Y: compactOuterFrame.h - 0.5
                    control2X: compactOuterFrame.notchBodyRight
                        + (1 - barSlot.notchCurveKappa) * barSlot.notchBodyRadius
                    control2Y: 0.5
                }
            }
        }

        Item {
            id: edgeBorder
            readonly property bool popupScreenActive:
                barSlot.root.isActivePopupScreenName(barSlot.screen ? barSlot.screen.name : "")
            readonly property real curvedInsetReveal: popupScreenActive
                ? barSlot.root.panelInsetReveal
                : 0
            readonly property real curvedInsetAnchor: barSlot.root.panelInsetX
            readonly property bool curvedInsetRendering: popupScreenActive
                && barSlot.root.panelInsetReady
                && curvedInsetAnchor > 0
                && (barSlot.root.anchoredPanelVisible || curvedInsetReveal > 0.001)
            readonly property real curvedInsetX: Math.max(0, Math.min(width,
                curvedInsetAnchor - continuousBarSurface.x))
            readonly property int curvedInsetPixel: Math.round(curvedInsetX)
            // The border is a straight line, so it has to stop where the silhouette
            // starts curving or it carries on past the corner as a stray hairline.
            // It draws on the desktop-facing edge, so it answers that edge's radius.
            readonly property int endInset: barSlot.root.barShellStyle === "notch"
                ? barSlot.notchBodyRadius
                : Math.round(barSlot.root.barPosition === "bottom"
                    ? continuousBarSurface.topCornerRadius
                    : continuousBarSurface.bottomCornerRadius)

            x: 0
            y: 0
            width: parent.width
            height: barSlot.root.v2BarHeight

            // Geometry/state owner only. The visible border and connected inset
            // are rendered after the widget island so fills can never cover them.
        }
    }

    // ── dim backdrop while unlocked (edit mode); click empty → lock ──
    Rectangle {
        parent: frameLayer.rest
        anchors.fill: parent
        color: "#000000"
        opacity: barSlot.root.barUnlocked ? 0.4 : 0.0
        visible: opacity > 0.001
        z: 1
        Behavior on opacity { NumberAnimation { duration: 180 } }
        MouseArea {
            anchors.fill: parent
            enabled: barSlot.root.barUnlocked
            onClicked: barSlot.root.barUnlocked = false
        }
    }

    // ── unlock drag&drop: ghost + state ──
    // RYOKU: free widget positioning
    // RYOKU: optional free movement
    readonly property bool freePlacement: barSlot.root.freePlacementEnabled === true
        && (barSlot.root.barShellStyle === "full" || barSlot.islandsShell)
    // RYOKU: keyboard precision free movement
    property string selectedFreeGid: ""
    onFreePlacementChanged: if (!freePlacement) selectedFreeGid = ""

    function nudgeFreeWidget(delta) {
        if (!freePlacement || !root.barUnlocked || !selectedFreeGid || dragActive || island.width < 1)
            return
        if (dragging) cancelDrag()
        var rows = [leftRowItem, centerRowItem, rightRowItem]
        var slots = [], selected = null
        for (var r = 0; r < rows.length; ++r) {
            var row = rows[r]
            if (!row || !row.rep) continue
            for (var i = 0; i < row.rep.count; ++i) {
                var it = row.rep.itemAt(i)
                if (!it || !it.hasContent || !it.autoShown || it.width < 1) continue
                var entry = { gid: it.gid, x: row.x + it.x + it.freeShift, w: it.width }
                slots.push(entry)
                if (entry.gid === selectedFreeGid) selected = entry
            }
        }
        if (!selected) { selectedFreeGid = ""; return }
        // Stay inside the same available gap; don't reorder or push neighbors.
        var margin = Math.max(island.rowInset, islandsShell ? shellOuterMargin + islandsPad : 5)
        var gap = Math.max(2, root.v2WidgetSpacing)
        var lo = margin, hi = island.width - margin - selected.w
        for (var j = 0; j < slots.length; ++j) {
            var other = slots[j]
            if (other.gid === selected.gid) continue
            if (other.x < selected.x)
                lo = Math.max(lo, other.x + other.w + gap)
            else
                hi = Math.min(hi, other.x - selected.w - gap)
        }
        // Avoid unexpected jumps if the current layout is already compressed.
        var next = selected.x + delta
        if (delta < 0) next = Math.max(lo, next)
        else next = Math.min(hi, next)
        if (next < lo - 0.01 || next > hi + 0.01
                || (delta < 0 && next >= selected.x)
                || (delta > 0 && next <= selected.x)) return
        root.setFreePosition(selected.gid, next / island.width)
    }

    property bool freeDrop: false
    property bool dragging: false          // ghost visible (incl. snap-back phase)
    property bool dragActive: false        // mouse currently down (follow cursor)
    property Item dragItem: null           // slot content mirrored by the ghost
    property var  srcModel: null           // source region model + index
    property int  srcIndex: -1
    property var  dropModel: null          // current drop-target model + index
    property int  dropIndex: -1
    property real ghostW: 0
    property real ghostH: 0
    property real ghostHomeX: 0
    property real ghostHomeY: 0
    property real ghostX: 0
    property real ghostY: 0
    function beginDrag(item, hx, hy, w, h, sm, si) {
        dragItem = item; ghostW = w; ghostH = h; ghostHomeX = hx; ghostHomeY = hy
        ghostX = hx; ghostY = hy; srcModel = sm; srcIndex = si
        freeDrop = false; dropModel = null; dropIndex = -1; dragActive = true; dragging = true
    }
    // which slot (model+index) is under a window-point?
    function slotAt(wx, wy) {
        var rows = [leftRowItem, centerRowItem, rightRowItem]
        for (var r = 0; r < rows.length; r++) {
            var rep = rows[r].rep
            for (var k = 0; k < rep.count; k++) {
                var it = rep.itemAt(k)
                if (!it || !it.visible || !it.autoShown || (barSlot.freePlacement && !it.hasContent)) continue
                var p = it.mapToItem(null, 0, 0)
                if (wx >= p.x && wx <= p.x + it.width && wy >= p.y && wy <= p.y + it.height)
                    return { model: rows[r].rmodel, index: k }
            }
        }
        return null
    }
    function moveDrag(wx, wy) {
        ghostX = wx - ghostW / 2; ghostY = wy - ghostH / 2
        var hit = slotAt(wx, wy)
        dropModel = hit ? hit.model : null
        dropIndex = hit ? hit.index : -1
        var point = island.mapFromItem(null, wx, wy)
        freeDrop = barSlot.freePlacement && (!hit || (hit.model === srcModel && hit.index === srcIndex))
            && point.x >= 0 && point.x <= island.width && point.y >= -8 && point.y <= island.height + 8
    }
    function endDrag() {
        dragActive = false
        var swapped = false
        if (dropModel && dropIndex >= 0 && !(dropModel === srcModel && dropIndex === srcIndex)) {
            var sg = srcModel.get(srcIndex).gid, tg = dropModel.get(dropIndex).gid
            if (barSlot.freePlacement) barSlot.root.clearFreePositions([sg, tg])
            srcModel.setProperty(srcIndex, "gid", tg)
            dropModel.setProperty(dropIndex, "gid", sg)
            swapped = true
        }
        if (!swapped && freeDrop && srcModel && srcIndex >= 0 && dragItem && island.width > 0
                && Math.abs(ghostX - ghostHomeX) > 4) {
            var pt = island.mapFromItem(null, ghostX, ghostY)
            var gid = srcModel.get(srcIndex).gid
            var parentSlot = dragItem.parent
            if (gid && parentSlot) {
                barSlot.root.setFreePosition(gid, (pt.x - parentSlot.pad) / island.width)
                dragging = false
                freeDrop = false
                dropModel = null; dropIndex = -1
                return
            }
        }
        freeDrop = false
        dropModel = null; dropIndex = -1
        if (swapped) { if (barSlot.root.barLayoutReady) saveLayout(); dragging = false }   // content swapped in place + persist
        else { ghostX = ghostHomeX; ghostY = ghostHomeY; snapTimer.restart() }   // snap back
    }
    Timer { id: snapTimer; interval: 240; onTriggered: barSlot.dragging = false }
    // abort a drag with no swap (ESC / ipc lock / backdrop-click while dragging, or a
    // compositor grab-cancel) → clear the ghost immediately so it can't freeze on screen
    function cancelDrag() {
        snapTimer.stop()
        freeDrop = false; dragActive = false; dragging = false; dragItem = null
        dropModel = null; dropIndex = -1
    }

    // ── bar layout (built from Theme.barLayout / shell.json qsbar.layout) ──
    // The order and membership of the three lanes is one document in shell.json,
    // keyed by widget id. This BarSlot renders it through the same slot machinery
    // it always had: base slots first, then extras, empties dropped. The retired
    // ~/.cache/quickshell_barorder_v2 is migrated once by Theme on first load.
    readonly property int leftBaseSlotCount: 10
    readonly property int centerBaseSlotCount: 1
    readonly property int rightBaseSlotCount: 7
    // Both side regions can reach the same total capacity. The right side has
    // fewer built-in groups, so it receives three more optional slots.
    readonly property int sideSlotCapacity: 13
    readonly property int leftExtraSlotLimit: sideSlotCapacity - leftBaseSlotCount
    readonly property int rightExtraSlotLimit: sideSlotCapacity - rightBaseSlotCount
    readonly property int centerExtraSlotLimit: 3
    function modelContains(m, gid) {
        for (var i = 0; i < m.count; i++) if (m.get(i).gid === gid) return true
        return false
    }
    function extraSlotCount(m, baseCount) { return Math.max(0, m.count - baseCount) }

    // gid <-> id. Built-ins resolve through the catalogue; a plugin rides the
    // layout under the gid "P:<id>" so it drags and persists like a built-in.
    function idToGid(id) {
        var g = barSlot.root.gidForId(id)
        if (g) return g
        if (barSlot.root.barPluginIsBar(id)) return "P:" + id
        return ""
    }
    function gidToId(gid) {
        if (!gid) return ""
        if (gid.substring(0, 2) === "P:") return gid.substring(2)
        return barSlot.root.idForGid(gid)
    }
    // Fill baseCount base slots in order, then extra slots for anything beyond;
    // trailing base slots stay empty (the return targets an in-place drag uses).
    // Rebuilding a row clears its ListModel, which destroys every slot in it
    // (each widget's state, and a plugin's service and api with it). barLayout
    // is a binding that re-derives on any plugin list change, a settings write
    // included, so the rebuild has to be a no-op when the row already holds
    // exactly these gids in this order.
    function buildModel(m, ids, baseCount) {
        ids = ids || []
        var gids = []
        for (var i = 0; i < ids.length; i++) {
            var g = idToGid(ids[i])
            if (g) gids.push(g)
        }
        var n = Math.max(baseCount, gids.length)
        if (m.count === n) {
            var same = true
            for (var j = 0; j < n; j++) {
                var row = m.get(j)
                var want = j < gids.length ? gids[j] : ""
                if (row.gid !== want || row.extra !== (j >= baseCount)) { same = false; break }
            }
            if (same) return
        }
        m.clear()
        for (var k = 0; k < n; k++)
            m.append({ gid: k < gids.length ? gids[k] : "", extra: k >= baseCount })
    }
    function applyLayout() {
        // Until Theme has loaded (or migrated) a real layout, keep the shipped
        // inline ListModel defaults rather than the empty/fallback binding.
        if (!barSlot.root.barLayoutReady) return
        var L = barSlot.root.barLayout
        if (!L) return
        buildModel(leftModel, L.left, leftBaseSlotCount)
        buildModel(centerModel, L.center, centerBaseSlotCount)
        buildModel(rightModel, L.right, rightBaseSlotCount)
    }
    function slotIds(m) {
        var ids = []
        for (var i = 0; i < m.count; i++) {
            var gid = m.get(i).gid
            if (gid === "") continue
            var id = gidToId(gid)
            if (id) ids.push(id)
        }
        return ids
    }
    function currentLayoutIds() {
        return {
            version: 1,
            left: slotIds(leftModel),
            center: slotIds(centerModel),
            right: slotIds(rightModel)
        }
    }
    function saveLayout() {
        barSlot.root.saveBarLayoutFromSlot(currentLayoutIds(), barSlot.screenName)
    }
    // Adding/removing an empty extra slot is a local editing affordance only:
    // empties are not part of the persisted layout, so there is nothing to save.
    function addExtraSlot(m, baseCount, maxExtraCount) {
        if (!m || extraSlotCount(m, baseCount) >= maxExtraCount) return
        m.append({ gid: "", extra: true })
    }
    function removeExtraSlot(m, index, baseCount) {
        if (!m || index < baseCount || index >= m.count) return
        var row = m.get(index)
        if (!row.extra || row.gid !== "") return
        m.remove(index, 1)
    }

    property var layoutController: ({
        ready: function () {
            return barSlot.root.barLayoutReady && barSlot.backingWindowVisible
        },
        applyLayout: function () { barSlot.applyLayout() }
    })

    Component.onCompleted: {
        if (!barSlot.root.activePopupScreenName) barSlot.root.activatePopupScreen(barSlot.screen)
        barSlot.root.registerBarLayoutController(barSlot.screenName, barSlot.layoutController)
        barSlot.applyLayout()
    }

    Component.onDestruction: {
        if (barSlot.root
                && barSlot.root.isActivePopupScreenName(barSlot.screenName)
                && barSlot.root.anyPopupVisible) {
            barSlot.root.closePopups()
        }
        barSlot.root.unregisterBarLayoutController(barSlot.screenName, barSlot.layoutController)
    }

    ShaderEffectSource {
        id: ghost
        sourceItem: barSlot.dragItem
        width: barSlot.ghostW; height: barSlot.ghostH
        x: barSlot.ghostX; y: barSlot.ghostY
        visible: barSlot.dragging
        z: 100
        // dim while dragging over empty space (no valid drop → snap-back)
        opacity: barSlot.dragActive ? ((barSlot.dropModel || barSlot.freeDrop) ? 0.95 : 0.45) : 0.92
        scale: barSlot.dragActive ? 1.06 : 1.0
        Behavior on opacity { NumberAnimation { duration: 120 } }
        Behavior on x { enabled: !barSlot.dragActive; NumberAnimation { duration: 230; easing.type: Easing.OutCubic } }
        Behavior on y { enabled: !barSlot.dragActive; NumberAnimation { duration: 230; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 120 } }
    }

    // ─────────────────────────── group registry ───────────────────────────
    Component {
        id: compLauncher
        LauncherWidget {
            root: barSlot.root
            readonly property real barContentLeftInset: logoPadding / 2
            readonly property real barContentRightInset: logoPadding / 2
        }
    }
    Component {
        id: compWorkspace
        WorkspaceWidget {
            root: barSlot.root
            screenName: barSlot.screenName
            readonly property real barContentLeftInset: 0
            readonly property real barContentRightInset: 0
        }
    }
    Component {
        id: compStatus
        Item {
            readonly property real barContentLeftInset: barSlot.root.v2IconGroupPadding
            readonly property real barContentRightInset: barSlot.root.v2IconGroupPadding
            readonly property real trayCaretX: trayWidget.x + trayWidget.width / 2
            implicitWidth: barSlot.root.modStatus && trayWidget.implicitWidth > 0
                ? Math.round(trayWidget.implicitWidth) + 2 * barSlot.root.v2IconGroupPadding : 0
            implicitHeight: 28
            visible: implicitWidth > 0.5
            opacity: barSlot.root.modStatus ? 1 : 0
            Behavior on implicitWidth { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            TrayWidget {
                id: trayWidget
                root: barSlot.root
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
            }
        }
    }
    Component {
        id: compNotifications
        Item {
            readonly property real barContentLeftInset: barSlot.root.v2IconGroupPadding
            readonly property real barContentRightInset: barSlot.root.v2IconGroupPadding
            readonly property real notifCaretX: notifWidget.x + notifWidget.width / 2
            implicitWidth: barSlot.root.modNotifications && notifWidget.implicitWidth > 0
                ? Math.round(notifWidget.implicitWidth) + 2 * barSlot.root.v2IconGroupPadding : 0
            implicitHeight: 28
            visible: implicitWidth > 0.5
            opacity: barSlot.root.modNotifications ? 1 : 0
            Behavior on implicitWidth { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            NotificationWidget {
                id: notifWidget
                root: barSlot.root
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
            }
        }
    }
    Component {
        id: compMem
        MemoryWidget {
            root: barSlot.root
            readonly property real barContentLeftInset: 9
            readonly property real barContentRightInset: 9
        }
    }
    Component {
        id: compCpu
        CpuWidget {
            root: barSlot.root
            readonly property real barContentLeftInset: 9
            readonly property real barContentRightInset: 9
        }
    }
    Component {
        id: compCpuTemperature
        CpuTemperatureWidget {
            root: barSlot.root
            readonly property real barContentLeftInset: 9
            readonly property real barContentRightInset: 9
        }
    }
    Component {
        id: compGpu
        GpuWidget {
            root: barSlot.root
            readonly property real barContentLeftInset: 9
            readonly property real barContentRightInset: 9
        }
    }
    Component {
        id: compStorage
        StorageWidget {
            root: barSlot.root
            readonly property real barContentLeftInset: 9
            readonly property real barContentRightInset: 9
        }
    }
    Component {
        id: compVol
        AudioWidget {
            root: barSlot.root
            readonly property real barContentLeftInset: 9
            readonly property real barContentRightInset: 9
        }
    }
    Component {
        id: compLayout

        LayoutWidget {
            root: barSlot.root
            readonly property real barContentLeftInset: 9
            readonly property real barContentRightInset: 9
        }
    }

    Component {
        id: compCenter                                   // G8: weather·clock·date·indicators
        Item {
            id: g8
            readonly property real barContentLeftInset: 9
            readonly property real barContentRightInset: 9
            readonly property color contentColor:
                barSlot.root.widgetContentColor("G8", barSlot.root.ink)
            readonly property real dashboardCaretX:
                centerRow.x + clock.x + clock.width / 2
            function openDash() {
                barSlot.root.activatePopupScreen(barSlot.screen)
                barSlot.root.openDashboard()
            }
            implicitWidth: Math.round(centerRow.implicitWidth) + 18
            implicitHeight: 28

            // ── responsive stage (narrow-monitor overlap fix) ──
            // Presentation-only inside G8 - never touches root.mod* user toggles.
            // Mutable state with hysteresis, NOT a computed property: downshift when
            // the CURRENT stage no longer fits (24px slack), upshift only when the
            // LARGER stage would fit with 48px slack - measured against that stage's
            // own needed width, else minimal⇄compact oscillates.
            property int stage: 0                        // 0 normal · 1 compact · 2 minimal
            readonly property bool showWeather: stage <= 1
            readonly property bool showDate:    stage === 0
            readonly property bool showIcons:   iconsRow.hasActive
            // needed widths per stage: reactive bindings over the UNCOLLAPSED content
            // (the stage-gated wrapper widths shrink and would mislead the upshift
            // decision). 18 = pill padding, 8 = row spacing per visible neighbour.
            readonly property real needMinimal: 18 + clock.implicitWidth
                + (showIcons && iconsRow.implicitWidth > 0.5 ? 8 + iconsRow.implicitWidth : 0)
            readonly property real needCompact: needMinimal
                + (weather.implicitWidth > 0.5 ? 8 + weather.implicitWidth : 0)
            readonly property real needNormal: needCompact
                + (dateLabel.implicitWidth > 0.5 ? 8 + dateLabel.implicitWidth : 0)
            function updateStage() {
                // compact only while G8 actually occupies the center slot: after a
                // drag swap G8 can sit in a SIDE row - its own width then feeds the
                // very side-row width that centerAvail is measured from, and the
                // stage delta (~weather+date) exceeds the 24/48px hysteresis window
                // → boundary-width flutter. As a side widget G8 stays at normal.
                if (!barSlot.modelContains(centerModel, "G8")) {
                    if (stage !== 0) stage = 0
                    return
                }
                var avail = island.g8AvailableWidth
                var s = stage
                if (s === 0 && needNormal  + 24 > avail) s = 1
                if (s === 1 && needCompact + 24 > avail) s = 2
                if (s === 2 && needCompact + 48 <= avail) s = 1
                if (s === 1 && needNormal  + 48 <= avail) s = 0
                if (s !== stage) stage = s
            }
            // publish the clock + status-icon floor width for the side-row budget
            Binding { target: island; property: "g8FloorWidth"; value: g8.needMinimal }
            // 80ms one-shot coalesces width flutter (track changes, tray churn)
            Timer { id: restageTimer; interval: 80; repeat: false; onTriggered: g8.updateStage() }
            onNeedNormalChanged:  restageTimer.restart()
            onNeedCompactChanged: restageTimer.restart()
            Connections { target: island; function onG8AvailableWidthChanged() { restageTimer.restart() } }
            Component.onCompleted: restageTimer.restart()

            // The whole G8 island (weather + clock + date) is one button: any click
            // opens the unified dashboard; right-click still flips 12h/24h. Sits
            // below centerRow so the status icons keep their own taps and the
            // weather/clock hover tooltips still fire (their MouseAreas are NoButton
            // and let the click fall through here).
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (e) => {
                    if (e.button === Qt.RightButton) TimeFormat.set24h(barSlot.root.clock12h)
                    else g8.openDash()
                }
            }
            Row {
                id: centerRow
                anchors.verticalCenter: parent.verticalCenter
                x: Math.round((parent.width - width) / 2)   // integer center → sharp text
                spacing: barSlot.root.v2SectionSpacing
                Item {                                   // weather wrapper (stage-gated)
                    id: weatherSlot
                    visible: width > 0.5
                    width: g8.showWeather ? weather.implicitWidth : 0
                    height: 28
                    clip: true
                    opacity: g8.showWeather ? 1 : 0
                    Behavior on width   { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    WeatherWidget {
                        id: weather
                        anchors.fill: parent
                        root: barSlot.root
                        onActivated: g8.openDash()
                    }
                }
                ClockWidget   { id: clock;   root: barSlot.root; onActivated: g8.openDash() }
                Item {                                   // date (stage-gated)
                    id: dateSlot
                    visible: width > 0.5
                    width: g8.showDate && barSlot.root.clockDateStyle !== "none" ? dateLabel.implicitWidth : 0
                    height: 28
                    clip: true
                    opacity: g8.showDate ? 1 : 0
                    Behavior on width   { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    Item {
                        id: dateLabel
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: clock.useMaterial ? (1 + materialDay.implicitWidth + Math.max(materialWeek.implicitWidth, materialMonth.implicitWidth) + 8) : classicDate.implicitWidth
                        width: implicitWidth
                        height: parent.height
                        UiText {
                            id: classicDate
                            visible: !clock.useMaterial
                            anchors.verticalCenter: parent.verticalCenter
                            text: {
                                var d = clock.now;
                                var style = barSlot.root.clockDateStyle;
                                var loc = Svc.Config.formatLoc;
                                var day = ("0" + d.getDate()).slice(-2);
                                var month = ("0" + (d.getMonth() + 1)).slice(-2);
                                var year = String(d.getFullYear());
                                var weekday = loc.standaloneDayName(d.getDay(), 1);
                                switch (style) {
                                case "none": return "";
                                case "iso": return year + "-" + month + "-" + day;
                                case "br": return day + "/" + month + "/" + year;
                                case "short-br": return day + "/" + month;
                                case "us": return month + "/" + day + "/" + year;
                                case "dot": return day + "." + month + "." + year;
                                case "day-month": return day + " " + loc.standaloneMonthName(d.getMonth(), 1);
                                case "weekday": return weekday + " · " + day + "/" + month;
                                default: return weekday + " " + d.getDate();
                                }
                            }
                            color: Qt.rgba(g8.contentColor.r, g8.contentColor.g, g8.contentColor.b, 0.5)
                            font.family: barSlot.root.mono
                            font.pixelSize: 10
                            font.letterSpacing: 0.5
                        }
                        Row {
                            id: materialDate
                            // Size independently of visibility: stage-gated dates must be
                            // able to grow back when the bar gains space.
                            width: dateLabel.implicitWidth
                            height: 28
                            visible: clock.useMaterial
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 1
                                height: 18
                                color: g8.contentColor
                                opacity: 0.3
                            }
                            UiText {
                                anchors.verticalCenter: parent.verticalCenter
                                id: materialDay
                                text: clock.pad(clock.now.getDate())
                                color: g8.contentColor
                                font.family: barSlot.root.mono
                                font.pixelSize: 16
                                font.weight: Font.Bold
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: -1
                                UiText {
                                    id: materialWeek
                                    text: Svc.Config.formatLoc.standaloneDayName(clock.now.getDay(), Locale.ShortFormat).toUpperCase()
                                    color: g8.contentColor
                                    font.family: barSlot.root.mono
                                    font.pixelSize: 8
                                    font.weight: Font.DemiBold
                                }
                                UiText {
                                    id: materialMonth
                                    text: Svc.Config.formatLoc.standaloneMonthName(clock.now.getMonth(), Locale.ShortFormat).toUpperCase()
                                    color: g8.contentColor
                                    font.family: barSlot.root.mono
                                    font.pixelSize: 9
                                    font.weight: Font.DemiBold
                                }
                            }
                        }
                    }
                }
                Item {                                   // indicator icons wrapper (stage-gated)
                    visible: g8.showIcons || width > 0.5
                    width: g8.showIcons ? iconsRow.implicitWidth : 0
                    height: 28
                    clip: true
                    opacity: g8.showIcons ? 1 : 0
                    Behavior on width   { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    Row {
                        id: iconsRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: barSlot.root.v2InlineSpacing
                        readonly property bool hasActive: dndInd.silenced || screenRecInd.recording
                        NotificationSilenceWidget{ id: dndInd;           root: barSlot.root; anchors.verticalCenter: parent.verticalCenter }
                        ScreenRecordWidget       { id: screenRecInd;     root: barSlot.root; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
        }
    }

    Component {
        id: compMpris
        MprisWidget {
            root: barSlot.root
            readonly property real barContentLeftInset: active ? 9 : 8
            readonly property real barContentRightInset: active ? 9 : 8
        }
    }
    Component {
        id: compQuick                                    // G10: idle-inhib · media · theme
        Item {
            readonly property real barContentLeftInset: barSlot.root.v2IconGroupPadding
            readonly property real barContentRightInset: barSlot.root.v2IconGroupPadding
            visible: implicitWidth > 0.5
            implicitWidth: barSlot.root.modQuick
                ? Math.round(qcRow.implicitWidth) + 2 * barSlot.root.v2IconGroupPadding
                : 0
            implicitHeight: 28
            opacity: barSlot.root.modQuick ? 1 : 0
            Behavior on implicitWidth { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on opacity      { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Row {
                id: qcRow
                anchors.verticalCenter: parent.verticalCenter
                x: Math.round((parent.width - width) / 2)
                spacing: barSlot.root.v2IconClusterSpacing
                IdleInhibitorWidget { root: barSlot.root; anchors.verticalCenter: parent.verticalCenter }
                MediaBrowserWidget  { root: barSlot.root; screen: barSlot.screen; anchors.verticalCenter: parent.verticalCenter }
                ThemeDisplayWidget  { root: barSlot.root; screen: barSlot.screen; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }
    Component {
        id: compNetwork
        NetworkWidget {
            root: barSlot.root
            readonly property real barContentLeftInset: 9
            readonly property real barContentRightInset: 9
        }
    }
    Component {
        id: compPower
        PowerProfileWidget {
            root: barSlot.root
            readonly property real barContentLeftInset: 9
            readonly property real barContentRightInset: 9
        }
    }
    Component {
        id: compBattery
        BatteryWidget {
            root: barSlot.root
            readonly property real barContentLeftInset: 9
            readonly property real barContentRightInset: 9
        }
    }
    Component {
        id: compBrightness
        BrightnessWidget {
            root: barSlot.root
            screen: barSlot.screen // RYOKU: brightness screen
            readonly property real barContentLeftInset: 9
            readonly property real barContentRightInset: 9
        }
    }
    Component {
        id: compBluetooth
        BluetoothWidget {
            root: barSlot.root
            readonly property real barContentLeftInset: 9
            readonly property real barContentRightInset: 9
        }
    }

    Component {
        id: compCava
        CavaWidget { root: barSlot.root }
    }

    Component {
        id: compGpuTemperature
        GpuTemperatureWidget { root: barSlot.root }
    }

    readonly property var registry: ({
        "G1": compLauncher, "G2": compWorkspace, "G3": compStatus,
        "G4": compMem, "G5": compCpu, "G6": compVol,
        "G8": compCenter,
        "G9": compMpris, "G10": compQuick, "G11": compNetwork,
        "G12": compBattery, "G13": compBrightness, "G14": compPower, "G15": compBluetooth,
        "G16": compCpuTemperature, "G17": compGpu, "G18": compStorage, "G19": compLayout, "G22": compNotifications, "G20": compCava, "G21": compGpuTemperature
    })

    // ───────────────────── reusable region row of slots ─────────────────────
    // RYOKU: telemetry labels are families, not fixed lane positions
    function telemetryFamily(gid) {
        var id = String(root.idForGid(gid) || "").toLowerCase().replace(/[^a-z0-9]/g, "")
        if (id === "memory" || id === "ram" || gid === "G4") return "ram"
        if (id === "cpu" || /cpu.*temp|temp.*cpu/.test(id) || gid === "G5" || gid === "G16") return "cpu"
        if (id === "gpu" || /gpu.*temp|temp.*gpu/.test(id) || gid === "G17") return "gpu"
        return ""
    }

    function telemetryDividers(items, maxGap) {
        var ordered = items.slice().sort(function(a,b) { return a.left - b.left })
        var out = []
        for (var i = 1; i < ordered.length; i++) {
            var a = ordered[i-1], b = ordered[i]
            var gap = b.left - a.right
            if (a.family && b.family && a.family !== b.family && gap >= 2 && gap <= maxGap)
                out.push(Math.round((a.right + b.left) / 2))
        }
        return out
    }

    component SlotRow: Row {
        id: slotRow
        property var rmodel
        property int baseCount
        property int maxExtraCount: 3
        property alias rep: repeater
        readonly property int extraCount: rmodel ? barSlot.extraSlotCount(rmodel, baseCount) : 0
        spacing: barSlot.root.v2WidgetSpacing
        height: 32
        // index of the LAST currently shown slot (skips disabled and auto-hidden
        // narrow-stage widgets) - a separator only makes sense BEFORE this gap.
        readonly property int lastVisibleIndex: {
            void(width)
            var last = -1
            for (var k = 0; k < repeater.count; k++) {
                var it = repeater.itemAt(k)
                if (it && it.hasContent && it.autoShown) last = k
            }
            return last
        }
        function nextVisibleSlot(afterIndex) {
            void(width)
            for (var i = afterIndex + 1; i < repeater.count; i++) {
                var candidate = repeater.itemAt(i)
                if (candidate && candidate.hasContent && candidate.autoShown) return candidate
            }
            return null
        }

        // CUSTOM: visual hardware pairs; no changes to persisted widget layout.
        function previousVisibleSlot(beforeIndex) {
            void(width)
            for (var i = beforeIndex - 1; i >= 0; i--) {
                var candidate = repeater.itemAt(i)
                if (candidate && candidate.hasContent && candidate.autoShown) return candidate
            }
            return null
        }
        function hardwarePair(a, b) {
            if (!a || !b || !a.hasContent || !b.hasContent || !a.autoShown || !b.autoShown) return false
            if (barSlot.root.barUnlocked) return false
            if (a.sepOn || a.hasVisualSurface || b.hasVisualSurface) return false
            if (a.gid === "G5" && b.gid === "G16")
                return ["cpu", "core"].indexOf(barSlot.root.barTemperatureSource) >= 0
            return a.gid === "G17" && b.gid === "G21"
        }

        Repeater {
            id: repeater
            model: rmodel
            delegate: Item {
                id: slot
                required property string gid
                required property bool extra
                required property int index
                readonly property real freeShift: barSlot.freePlacement ? (island.freeOffsets[gid] || 0) : 0
                transform: Translate { x: slot.freeShift }
                readonly property bool isPlugin: slot.gid.substring(0, 2) === "P:"
                readonly property string pluginId: slot.isPlugin ? slot.gid.substring(2) : ""
                readonly property bool occupied: gid !== ""
                    && (slot.isPlugin || barSlot.registry[gid] !== undefined)
                // workspace draws a pill 4px wider than its implicitWidth on each
                // side; pad its slot symmetrically so inter-group gaps stay uniform.
                readonly property int pad: (slot.gid === "G2" ? barSlot.root.wsPillPad : 0) + barSlot.root.widgetPad(slot.gid)
                readonly property var contentItem: ldr.item
                readonly property bool hasContent: occupied && Math.round(ldr.implicitWidth) > 0.5
                readonly property real contentLeftInset: contentItem
                    ? contentItem.barContentLeftInset : 0
                readonly property real contentRightInset: contentItem
                    ? contentItem.barContentRightInset : 0
                readonly property bool hasVisualSurface:
                    barSlot.root.widgetHasFill(gid) || barSlot.root.widgetHasBorder(gid)
                readonly property real visualLeftEdge: pad
                    + (hasVisualSurface ? 0 : contentLeftInset)
                readonly property real visualRightEdge: pad + hardwareLabelWidth
                    + Math.round(ldr.implicitWidth)
                    - (hasVisualSurface ? 0 : contentRightInset)
                readonly property var nextVisualSlot: slotRow.nextVisibleSlot(index)
                readonly property real nextVisualLeftEdge: nextVisualSlot
                    ? nextVisualSlot.x + nextVisualSlot.freeShift - slot.x - slot.freeShift + nextVisualSlot.visualLeftEdge
                    : visualRightEdge + slotRow.spacing
                readonly property real unsetSeparatorCenterX:
                    (visualRightEdge + nextVisualLeftEdge) / 2
                // CUSTOM: only neighboring, visible usage/temperature widgets pair.
                readonly property var hardwarePreviousSlot: slotRow.previousVisibleSlot(index)
                readonly property bool hardwarePairStart: slotRow.hardwarePair(slot, nextVisualSlot)
                readonly property bool hardwarePairEnd: slotRow.hardwarePair(hardwarePreviousSlot, slot)
                // CUSTOM: minimal hardware labels; reserve real width for text.
                readonly property bool hardwareLabelShown: !barSlot.root.barUnlocked
                    && !hasVisualSurface && (gid === "G4" || gid === "G5" || gid === "G17")
                readonly property real hardwareLabelWidth: hardwareLabelShown
                    ? Math.ceil(hardwareLabel.implicitWidth) + 5 : 0
                readonly property bool placeholderShown: !occupied && barSlot.root.barUnlocked && !barSlot.freePlacement
                // user-set separator after this widget: extra width is part of BOTH
                // width recipes so the narrow-stage budget stays stage-independent.
                readonly property bool sepOn: !barSlot.telemetryFamily(slot.gid) && ryokuManualSepOn
                readonly property bool ryokuManualSepOn: occupied && gid !== "G8" && barSlot.root.sepAfter(gid)
                readonly property int sepW: 15
                readonly property real naturalSlotWidth: placeholderShown
                    ? 28
                    : Math.round(ldr.implicitWidth) + hardwareLabelWidth + 2 * pad + (sepOn && hasContent ? sepW : 0)
                // Empty edit slots do not influence the locked narrow-layout budget.
                readonly property real budgetSlotWidth: hasContent
                    ? Math.round(ldr.implicitWidth) + hardwareLabelWidth + 2 * pad + (sepOn ? sepW : 0)
                    : 0
                readonly property bool autoShown: placeholderShown
                    || (occupied && island.groupVisibleAtStage(slot.gid, island.narrowStage))
                onBudgetSlotWidthChanged: island.scheduleNarrowUpdate()
                width: autoShown ? naturalSlotWidth : 0
                height: 32
                visible: placeholderShown || (hasContent && (autoShown || width > 0.5))
                opacity: (autoShown ? 1 : 0) * barSlot.root.widgetOpacity(slot.gid)
                Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                Rectangle {
                    id: widgetColorSurface
                    readonly property real insetLocalX: {
                        void(edgeBorder.curvedInsetPixel)
                        var point = mapFromItem(edgeBorder, edgeBorder.curvedInsetPixel, 0)
                        return point.x
                    }
                    readonly property real edgeBaselineLocalY: {
                        void(edgeBorder.curvedInsetReveal)
                        var edgeY = barSlot.root.barPosition === "bottom"
                            ? 0.5
                            : barSlot.root.v2BarHeight - 0.5
                        return mapFromItem(edgeBorder,
                            edgeBorder.curvedInsetPixel, edgeY).y
                    }
                    readonly property real edgeTipLocalY: {
                        void(edgeBorder.curvedInsetReveal)
                        var edgeY = barSlot.root.barPosition === "bottom"
                            ? 0.5 + 5 * edgeBorder.curvedInsetReveal
                            : barSlot.root.v2BarHeight - 0.5
                                - 5 * edgeBorder.curvedInsetReveal
                        return mapFromItem(edgeBorder,
                            edgeBorder.curvedInsetPixel, edgeY).y
                    }
                    readonly property bool insetCrossesSurface:
                        insetLocalX > radius + 6
                        && insetLocalX < width - radius - 6
                    readonly property bool connectedFillContour:
                        barSlot.root.widgetHasFill(slot.gid)
                        && edgeBorder.curvedInsetRendering
                        && insetCrossesSurface
                    readonly property bool connectedBorderCut:
                        barSlot.root.widgetHasBorder(slot.gid)
                        && edgeBorder.curvedInsetRendering
                        && insetCrossesSurface
                    readonly property real cutHalfWidth:
                        6 * edgeBorder.curvedInsetReveal
                    readonly property real fillCurveHalfWidth:
                        7 * edgeBorder.curvedInsetReveal
                    readonly property real fillCurveTangentControl:
                        4.25 * edgeBorder.curvedInsetReveal
                    readonly property real fillCurveTipControl:
                        2 * edgeBorder.curvedInsetReveal
                    x: slot.pad
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(ldr.implicitWidth)
                    // Keep every optional fill/border surface slightly inset from
                    // the bar edges so all widget treatments share one geometry.
                    height: 24
                    radius: barSlot.root.widgetRadius(slot.gid)
                    clip: true
                    visible: slot.occupied && slot.hasContent && slot.autoShown
                        && (barSlot.root.widgetHasFill(slot.gid)
                            || barSlot.root.widgetHasBorder(slot.gid))
                    color: connectedFillContour
                        ? "transparent"
                        : barSlot.root.widgetFillColor(slot.gid)
                    border.color: barSlot.root.widgetBorderColor(slot.gid)
                    border.width: barSlot.root.widgetHasBorder(slot.gid)
                        && !connectedBorderCut
                        ? barSlot.root.widgetBorderWidth(slot.gid)
                        : 0
                    Behavior on color {
                        enabled: !edgeBorder.curvedInsetRendering
                        ColorAnimation { duration: 140 }
                    }

                    // Use the bar indentation's exact cubic geometry. Its baseline
                    // lies outside this inset 24px surface; clipping therefore keeps
                    // only the tiny real intersection instead of inventing another
                    // caret or a rectangular hole in the widget fill.
                    Shape {
                        anchors.fill: parent
                        visible: widgetColorSurface.connectedFillContour
                            && barSlot.root.barPosition !== "bottom"
                        antialiasing: true
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeColor: "transparent"
                            fillColor: barSlot.root.widgetFillColor(slot.gid)
                            startX: widgetColorSurface.radius
                            startY: 0
                            PathLine { x: widgetColorSurface.width - widgetColorSurface.radius; y: 0 }
                            PathQuad {
                                x: widgetColorSurface.width; y: widgetColorSurface.radius
                                controlX: widgetColorSurface.width; controlY: 0
                            }
                            PathLine { x: widgetColorSurface.width; y: widgetColorSurface.height - widgetColorSurface.radius }
                            PathQuad {
                                x: widgetColorSurface.width - widgetColorSurface.radius
                                y: widgetColorSurface.height
                                controlX: widgetColorSurface.width
                                controlY: widgetColorSurface.height
                            }
                            PathLine {
                                x: widgetColorSurface.insetLocalX
                                    + widgetColorSurface.fillCurveHalfWidth
                                y: widgetColorSurface.edgeBaselineLocalY
                            }
                            PathCubic {
                                x: widgetColorSurface.insetLocalX
                                y: widgetColorSurface.edgeTipLocalY
                                control1X: widgetColorSurface.insetLocalX
                                    + widgetColorSurface.fillCurveTangentControl
                                control1Y: widgetColorSurface.edgeBaselineLocalY
                                control2X: widgetColorSurface.insetLocalX
                                    + widgetColorSurface.fillCurveTipControl
                                control2Y: widgetColorSurface.edgeTipLocalY
                            }
                            PathCubic {
                                x: widgetColorSurface.insetLocalX
                                    - widgetColorSurface.fillCurveHalfWidth
                                y: widgetColorSurface.edgeBaselineLocalY
                                control1X: widgetColorSurface.insetLocalX
                                    - widgetColorSurface.fillCurveTipControl
                                control1Y: widgetColorSurface.edgeTipLocalY
                                control2X: widgetColorSurface.insetLocalX
                                    - widgetColorSurface.fillCurveTangentControl
                                control2Y: widgetColorSurface.edgeBaselineLocalY
                            }
                            PathLine { x: widgetColorSurface.radius; y: widgetColorSurface.height }
                            PathQuad {
                                x: 0; y: widgetColorSurface.height - widgetColorSurface.radius
                                controlX: 0; controlY: widgetColorSurface.height
                            }
                            PathLine { x: 0; y: widgetColorSurface.radius }
                            PathQuad {
                                x: widgetColorSurface.radius; y: 0
                                controlX: 0; controlY: 0
                            }
                        }
                    }

                    Shape {
                        anchors.fill: parent
                        visible: widgetColorSurface.connectedFillContour
                            && barSlot.root.barPosition === "bottom"
                        antialiasing: true
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeColor: "transparent"
                            fillColor: barSlot.root.widgetFillColor(slot.gid)
                            startX: widgetColorSurface.radius
                            startY: 0
                            PathLine {
                                x: widgetColorSurface.insetLocalX
                                    - widgetColorSurface.fillCurveHalfWidth
                                y: widgetColorSurface.edgeBaselineLocalY
                            }
                            PathCubic {
                                x: widgetColorSurface.insetLocalX
                                y: widgetColorSurface.edgeTipLocalY
                                control1X: widgetColorSurface.insetLocalX
                                    - widgetColorSurface.fillCurveTangentControl
                                control1Y: widgetColorSurface.edgeBaselineLocalY
                                control2X: widgetColorSurface.insetLocalX
                                    - widgetColorSurface.fillCurveTipControl
                                control2Y: widgetColorSurface.edgeTipLocalY
                            }
                            PathCubic {
                                x: widgetColorSurface.insetLocalX
                                    + widgetColorSurface.fillCurveHalfWidth
                                y: widgetColorSurface.edgeBaselineLocalY
                                control1X: widgetColorSurface.insetLocalX
                                    + widgetColorSurface.fillCurveTipControl
                                control1Y: widgetColorSurface.edgeTipLocalY
                                control2X: widgetColorSurface.insetLocalX
                                    + widgetColorSurface.fillCurveTangentControl
                                control2Y: widgetColorSurface.edgeBaselineLocalY
                            }
                            PathLine { x: widgetColorSurface.width - widgetColorSurface.radius; y: 0 }
                            PathQuad {
                                x: widgetColorSurface.width; y: widgetColorSurface.radius
                                controlX: widgetColorSurface.width; controlY: 0
                            }
                            PathLine { x: widgetColorSurface.width; y: widgetColorSurface.height - widgetColorSurface.radius }
                            PathQuad {
                                x: widgetColorSurface.width - widgetColorSurface.radius
                                y: widgetColorSurface.height
                                controlX: widgetColorSurface.width
                                controlY: widgetColorSurface.height
                            }
                            PathLine { x: widgetColorSurface.radius; y: widgetColorSurface.height }
                            PathQuad {
                                x: 0; y: widgetColorSurface.height - widgetColorSurface.radius
                                controlX: 0; controlY: widgetColorSurface.height
                            }
                            PathLine { x: 0; y: widgetColorSurface.radius }
                            PathQuad {
                                x: widgetColorSurface.radius; y: 0
                                controlX: 0; controlY: 0
                            }
                        }
                    }

                    // While this widget's connected panel is open, redraw the
                    // rounded border as one antialiased path with a small gap only
                    // on the panel-facing edge. The gap follows the bar-notch reveal.
                    Shape {
                        anchors.fill: parent
                        visible: widgetColorSurface.connectedBorderCut
                            && barSlot.root.barPosition !== "bottom"
                        antialiasing: true
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeColor: barSlot.root.widgetBorderColor(slot.gid)
                            strokeWidth: barSlot.root.widgetBorderWidth(slot.gid)
                            fillColor: "transparent"
                            capStyle: ShapePath.FlatCap
                            joinStyle: ShapePath.RoundJoin
                            startX: widgetColorSurface.radius
                            startY: 0.5
                            PathLine { x: widgetColorSurface.width - widgetColorSurface.radius; y: 0.5 }
                            PathArc {
                                x: widgetColorSurface.width - 0.5
                                y: widgetColorSurface.radius
                                radiusX: widgetColorSurface.radius
                                radiusY: widgetColorSurface.radius
                            }
                            PathLine { x: widgetColorSurface.width - 0.5; y: widgetColorSurface.height - widgetColorSurface.radius }
                            PathArc {
                                x: widgetColorSurface.width - widgetColorSurface.radius
                                y: widgetColorSurface.height - 0.5
                                radiusX: widgetColorSurface.radius
                                radiusY: widgetColorSurface.radius
                            }
                            PathLine {
                                x: widgetColorSurface.insetLocalX + widgetColorSurface.cutHalfWidth
                                y: widgetColorSurface.height - 0.5
                            }
                            PathMove {
                                x: widgetColorSurface.insetLocalX - widgetColorSurface.cutHalfWidth
                                y: widgetColorSurface.height - 0.5
                            }
                            PathLine { x: widgetColorSurface.radius; y: widgetColorSurface.height - 0.5 }
                            PathArc {
                                x: 0.5
                                y: widgetColorSurface.height - widgetColorSurface.radius
                                radiusX: widgetColorSurface.radius
                                radiusY: widgetColorSurface.radius
                            }
                            PathLine { x: 0.5; y: widgetColorSurface.radius }
                            PathArc {
                                x: widgetColorSurface.radius
                                y: 0.5
                                radiusX: widgetColorSurface.radius
                                radiusY: widgetColorSurface.radius
                            }
                        }
                    }

                    Shape {
                        anchors.fill: parent
                        visible: widgetColorSurface.connectedBorderCut
                            && barSlot.root.barPosition === "bottom"
                        antialiasing: true
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeColor: barSlot.root.widgetBorderColor(slot.gid)
                            strokeWidth: barSlot.root.widgetBorderWidth(slot.gid)
                            fillColor: "transparent"
                            capStyle: ShapePath.FlatCap
                            joinStyle: ShapePath.RoundJoin
                            startX: widgetColorSurface.radius
                            startY: 0.5
                            PathLine {
                                x: widgetColorSurface.insetLocalX - widgetColorSurface.cutHalfWidth
                                y: 0.5
                            }
                            PathMove {
                                x: widgetColorSurface.insetLocalX + widgetColorSurface.cutHalfWidth
                                y: 0.5
                            }
                            PathLine { x: widgetColorSurface.width - widgetColorSurface.radius; y: 0.5 }
                            PathArc {
                                x: widgetColorSurface.width - 0.5
                                y: widgetColorSurface.radius
                                radiusX: widgetColorSurface.radius
                                radiusY: widgetColorSurface.radius
                            }
                            PathLine { x: widgetColorSurface.width - 0.5; y: widgetColorSurface.height - widgetColorSurface.radius }
                            PathArc {
                                x: widgetColorSurface.width - widgetColorSurface.radius
                                y: widgetColorSurface.height - 0.5
                                radiusX: widgetColorSurface.radius
                                radiusY: widgetColorSurface.radius
                            }
                            PathLine { x: widgetColorSurface.radius; y: widgetColorSurface.height - 0.5 }
                            PathArc {
                                x: 0.5
                                y: widgetColorSurface.height - widgetColorSurface.radius
                                radiusX: widgetColorSurface.radius
                                radiusY: widgetColorSurface.radius
                            }
                            PathLine { x: 0.5; y: widgetColorSurface.radius }
                            PathArc {
                                x: widgetColorSurface.radius
                                y: 0.5
                                radiusX: widgetColorSurface.radius
                                radiusY: widgetColorSurface.radius
                            }
                        }
                    }
                }

                // A plugin slot hosts the plugin's service + content (glyph
                // density) exactly as the retired fixed plugin Repeater did, but
                // inside the drag-reorderable slot so it moves like any widget.
                Component {
                    id: pluginHostComp
                    Item {
                        id: pluginHostRoot
                        readonly property var entry: barSlot.root.barPluginEntryFor(slot.pluginId)
                        readonly property string versionQuery: entry && entry.version
                            ? "?v=" + encodeURIComponent(entry.version) : ""
                        readonly property real barContentLeftInset: 6
                        readonly property real barContentRightInset: 6
                        implicitWidth: pluginContentSlot.item
                            ? Math.max(1, pluginContentSlot.item.implicitWidth) + 12 : 0
                        implicitHeight: 32

                        // The plugin's handle (docs/plugins.md "pluginApi"): the
                        // service, its settings, its dirs, and on the bar the panel
                        // it may open under its glyph. saveSetting persists through
                        // the placement tool, the only writer of plugins.json, and
                        // pluginSettings re-derives on that file's change.
                        property var api: QtObject {
                            readonly property var mainInstance: pluginServiceSlot.item
                            readonly property var pluginSettings: (pluginHostRoot.entry
                                && pluginHostRoot.entry.placement
                                && pluginHostRoot.entry.placement.settings)
                                ? pluginHostRoot.entry.placement.settings : ({})
                            readonly property string pluginDir: pluginHostRoot.entry ? pluginHostRoot.entry.dir : ""
                            readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state"))
                                + "/ryoku/plugins/" + slot.pluginId
                            readonly property bool panelOpen: barSlot.root.pluginPanelId === slot.pluginId
                            readonly property bool hasPanel: !!(pluginHostRoot.entry && pluginHostRoot.entry.manifest
                                && pluginHostRoot.entry.manifest.entryPoints
                                && pluginHostRoot.entry.manifest.entryPoints.panel)
                            function saveSetting(key, value) {
                                var obj = ({}); obj[String(key)] = value
                                barSlot.root._placePlugin([slot.pluginId, "settings", JSON.stringify(obj)])
                            }
                            function saveSettings() {}
                            function openPanel() { if (hasPanel) barSlot.root.openPluginPanel(slot.pluginId, this) }
                            function closePanel() { if (panelOpen) barSlot.root.closePluginPanel() }
                            function togglePanel() { if (hasPanel) barSlot.root.togglePluginPanel(slot.pluginId, this) }
                            Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", stateDir])
                        }

                        PluginObjectSlot {
                            id: pluginServiceSlot
                            source: pluginHostRoot.entry
                                ? "file://" + pluginHostRoot.entry.dir + "/service/Main.qml" + pluginHostRoot.versionQuery : ""
                            configure: (service) => { service.pluginApi = pluginHostRoot.api }
                        }
                        PluginObjectSlot {
                            id: pluginContentSlot
                            // the kit slot is 0x0 by design; size it to the plugin's
                            // own report so centring puts the glyph on the bar axis.
                            width: pluginContentSlot.item ? pluginContentSlot.item.implicitWidth : 0
                            height: pluginContentSlot.item ? pluginContentSlot.item.implicitHeight : 0
                            anchors.centerIn: parent
                            source: pluginHostRoot.entry
                                ? "file://" + pluginHostRoot.entry.dir + "/content/Widget.qml" + pluginHostRoot.versionQuery : ""
                            configure: (content) => {
                                content.pluginApi = pluginHostRoot.api
                                content.density = "glyph"
                                content.widthBudget = 220
                                content.active = true
                            }
                        }
                    }
                }

                // CUSTOM: minimal hardware style, no surrounding frame.
                Text {
                    id: hardwareLabel
                    visible: slot.hardwareLabelShown && slot.hasContent && slot.autoShown
                    x: slot.pad + slot.contentLeftInset
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: slot.gid === "G4" ? 1 : 0
                    text: slot.gid === "G4" ? "RAM" : (slot.gid === "G5" ? "CPU" : "GPU")
                    color: "#ffffff"
                    opacity: 1.0
                    font.family: barSlot.root.mono
                    font.pixelSize: 10
                    renderType: slot.gid === "G4" ? Text.NativeRendering : Text.QtRendering
                    font.hintingPreference: slot.gid === "G4" ? Font.PreferFullHinting : Font.PreferDefaultHinting
                    font.weight: Font.DemiBold
                }
                Text {
                    visible: slot.hardwarePairStart && !sepMa.containsMouse
                    x: slot.unsetSeparatorCenterX - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    text: "·"
                    color: barSlot.root.ink
                    opacity: 0.55
                    font.family: barSlot.root.mono
                    font.pixelSize: 12
                }
                // CUSTOM: visible divider between adjacent CPU/GPU groups.
                Rectangle {
                    visible: !barSlot.root.barUnlocked && slot.hasContent && slot.autoShown
                        && slot.nextVisualSlot !== null && slot.nextVisualSlot !== undefined
                        && ((slot.gid === "G16" && slot.nextVisualSlot.gid === "G17")
                            || (slot.gid === "G21" && slot.nextVisualSlot.gid === "G5"))
                    x: slot.sepOn && !barSlot.islandsShell
                        ? slot.width - slot.pad - 5
                        : Math.round(slot.unsetSeparatorCenterX - 0.5)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 14
                    z: 50
                    color: barSlot.root.ink
                    opacity: 0.65
                }

                Loader {
                    id: ldr
                    x: slot.pad + slot.hardwareLabelWidth
                    anchors.verticalCenter: parent.verticalCenter
                    sourceComponent: !slot.occupied ? null
                        : (slot.isPlugin ? pluginHostComp : barSlot.registry[slot.gid])
                    // dim the original while its ghost is being dragged
                    opacity: (barSlot.dragItem === ldr && barSlot.dragActive) ? 0.25 : 1.0
                }

                // Thin vertical divider centered in the widened right gap. Islands
                // express the same split as a pill break, so it is redundant there.
                Rectangle {
                    visible: slot.sepOn && slot.hasContent && slot.autoShown
                        && !barSlot.islandsShell
                    x: slot.width - slot.pad - 5
                    width: 1
                    height: 14
                    anchors.verticalCenter: parent.verticalCenter
                    color: sepMa.containsMouse ? barSlot.root.seal : barSlot.root.sep
                    Behavior on color { ColorAnimation { duration: 120 } }
                }

                // Quiet drop slot in edit mode. Added empty slots can be removed;
                // an empty base slot remains as the return target for its widget.
                Rectangle {
                    id: emptySlot
                    anchors.centerIn: parent
                    width: 28
                    height: 28
                    radius: barSlot.root.tileRadius
                    visible: slot.placeholderShown
                    color: removeMa.containsMouse ? barSlot.root.fillHover : barSlot.root.fillIdle
                    border.color: removeMa.containsMouse ? barSlot.root.seal : barSlot.root.sep
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: slot.extra ? "×" : "·"
                        color: removeMa.containsMouse ? barSlot.root.seal : barSlot.root.sumi
                        font.family: barSlot.root.mono
                        font.pixelSize: slot.extra ? 12 : 14
                    }

                    MouseArea {
                        id: removeMa
                        anchors.fill: parent
                        enabled: slot.extra && !barSlot.dragging
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: barSlot.removeExtraSlot(rmodel, slot.index, slotRow.baseCount)
                    }
                }

                // ── drag-catcher: only in unlock mode, overlays the widget ──
                MouseArea {
                    anchors.fill: parent
                    enabled: barSlot.root.barUnlocked && slot.occupied && slot.hasContent && slot.autoShown
                    visible: enabled
                    z: 25
                    preventStealing: true
                    cursorShape: Qt.OpenHandCursor
                    onPressed: {
                        if (barSlot.freePlacement) {
                            barSlot.selectedFreeGid = slot.gid
                            island.forceActiveFocus()
                        }
                        var p = ldr.mapToItem(null, 0, 0)
                        barSlot.beginDrag(ldr, p.x, p.y, Math.round(ldr.implicitWidth), slot.height, rmodel, slot.index)
                    }
                    onPositionChanged: (e) => {
                        if (!barSlot.dragging) return
                        var w = mapToItem(null, e.x, e.y)
                        barSlot.moveDrag(w.x, w.y)
                    }
                    onReleased: barSlot.endDrag()
                    onCanceled: barSlot.cancelDrag()
                }
                Rectangle {
                    anchors.fill: parent
                    radius: barSlot.shellRadius
                    color: Qt.rgba(barSlot.accent.r, barSlot.accent.g, barSlot.accent.b, 0.18)
                    border.color: barSlot.accent
                    border.width: 2
                    z: 26
                    visible: barSlot.dragging
                        && barSlot.dropModel === rmodel && barSlot.dropIndex === slot.index
                        && !(barSlot.srcModel === rmodel && barSlot.srcIndex === slot.index)
                }

                Rectangle {
                    anchors.fill: parent
                    radius: barSlot.shellRadius
                    color: "transparent"
                    border.color: barSlot.accent
                    border.width: 2
                    z: 27
                    visible: barSlot.root.barUnlocked && barSlot.freePlacement
                        && slot.hasContent && slot.autoShown
                        && barSlot.selectedFreeGid === slot.gid
                }

                // ── separator toggle for the gap AFTER this slot (hover-revealed,
                //    V1 split-point pattern - click sets/clears the thin divider) ──
                Item {
                    visible: slot.gid !== "G8" && slot.autoShown && slot.hasContent && slot.index < slotRow.lastVisibleIndex
                    width: 14
                    height: slot.height
                    // The active handle sits exactly over the rendered divider.
                    // For a filled widget, the unset point follows the fill's real
                    // right edge instead of an independently reconstructed width.
                    x: slot.sepOn
                        ? Math.round(slot.width - slot.pad - 4.5 - width / 2)
                        : slot.unsetSeparatorCenterX - width / 2
                    z: 30
                    Text {
                        anchors.centerIn: parent
                        visible: !slot.sepOn
                        text: "•"
                        color: barSlot.root.sumi
                        font.pixelSize: 10; font.family: barSlot.root.mono
                        opacity: sepMa.containsMouse ? 0.9 : 0.0          // hover-revealed
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                    }
                    MouseArea {
                        id: sepMa
                        enabled: !barSlot.telemetryFamily(slot.gid)
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: barSlot.root.toggleSep(slot.gid)
                    }
                }
            }
        }

        Rectangle {
            id: addSlot
            width: visible ? 28 : 0
            height: 28
            anchors.verticalCenter: parent.verticalCenter
            radius: barSlot.root.tileRadius
            visible: barSlot.root.barUnlocked && !barSlot.freePlacement
                && slotRow.extraCount < slotRow.maxExtraCount
            color: addMa.containsMouse ? barSlot.root.fillActive : barSlot.root.fillIdle
            border.color: addMa.containsMouse ? barSlot.root.seal : barSlot.root.sep
            border.width: 1
            Behavior on color { ColorAnimation { duration: 120 } }

            Text {
                anchors.centerIn: parent
                text: "+"
                color: addMa.containsMouse ? barSlot.root.seal : barSlot.root.ink
                font.family: barSlot.root.mono
                font.pixelSize: 14
            }

            MouseArea {
                id: addMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: barSlot.addExtraSlot(rmodel, slotRow.baseCount,
                    slotRow.maxExtraCount)
            }
        }
    }

    Item {
        id: island
        parent: frameLayer.rest
        transform: Translate { y: barSlot.hideShift }
        // The backing layer-window remains full-screen, but the visible/content
        // island follows the selected shell surface. This preserves stable
        // layer-shell resources while Fit/Notch resize with their visible rows.
        x: continuousBarSurface.x
        width: continuousBarSurface.width
        height: barSlot.root.v2BarHeight
        y: barSlot.root.barPosition === "bottom"
            ? parent.height - height - barSlot.gapLead
            : barSlot.gapLead
        z: 2                                  // above the dim backdrop
        focus: barSlot.root.barUnlocked       // receive keys while unlocked
        Keys.onEscapePressed: barSlot.root.barUnlocked = false
        Keys.onPressed: function(event) {
            if (!barSlot.root.barUnlocked || !barSlot.freePlacement || !barSlot.selectedFreeGid)
                return
            if (event.key === Qt.Key_Home && barSlot.selectedFreeGid === barSlot.root.gidForId("clock")) {
                barSlot.root.centerFreeClock()
                event.accepted = true
                return
            }
            if (event.key !== Qt.Key_Left && event.key !== Qt.Key_Right) return
            var step = (event.modifiers & Qt.ShiftModifier) ? 10 : 1
            barSlot.nudgeFreeWidget(event.key === Qt.Key_Left ? -step : step)
            event.accepted = true
        }

        readonly property int fitPadding: 8
        // Compact shells pack the clusters flush, leaving the gap stream no
        // channel to flow through; open a wider one while an animation runs.
        readonly property int fitRegionGap: 12
        readonly property int fitRegionCount:
            (leftRowItem.implicitWidth > 0.5 ? 1 : 0)
            + (centerRowItem.implicitWidth > 0.5 ? 1 : 0)
            + (rightRowItem.implicitWidth > 0.5 ? 1 : 0)
        readonly property real fitNaturalWidth: Math.ceil(
            2 * fitPadding
            + leftRowItem.implicitWidth + centerRowItem.implicitWidth
            + rightRowItem.implicitWidth
            + Math.max(0, fitRegionCount - 1) * fitRegionGap)

        // edit-mode frame around the bar while unlocked (gentle pulse)
        Rectangle {
            anchors.fill: parent
            radius: continuousBarSurface.desktopCornerRadius
            color: "transparent"
            border.color: barSlot.accent
            border.width: barSlot.root.barUnlocked ? 1 : 0    // width 0 hides it when locked
            z: 40
            SequentialAnimation on opacity {
                running: barSlot.root.barUnlocked
                loops: Animation.Infinite
                NumberAnimation { from: 1.0; to: 0.45; duration: 900; easing.type: Easing.InOutSine }
                NumberAnimation { from: 0.45; to: 1.0; duration: 900; easing.type: Easing.InOutSine }
            }
        }

        // DOUBLE-click EMPTY bar area → unlock (sits below widgets and edit slots).
        // double-click so a stray single click while aiming for Control/Volume can't
        // accidentally trigger unlock. (lock again via dim backdrop click / ESC.)
        MouseArea {
            anchors.fill: parent
            z: -1
            onDoubleClicked: barSlot.root.barUnlocked = true
        }

        // ── Center-region collision handling (narrow-monitor overlap fix) ──
        // free span between the side rows; the only stage-decision input - reads
        // ONLY left/right geometry (never the center row), so stage changes that
        // resize G8 cannot feed back into this value (no binding loop).
        readonly property int centerGap: 12
        // Pull the first and last groups 2px closer to the physical screen edge.
        // RYOKU: free widget positioning
        // Keep the base lane models intact. Only translate their visible slots.
        // Normalised screen positions survive reloads and smaller monitors.
        // A forward/backward packing pass prevents collisions.
        readonly property var freeOffsets: {
            var map = barSlot.root.freePositions || ({})
            if (!barSlot.freePlacement || !Object.keys(map).length || width < 1) return ({})
            var pinned = null
            var entries = [], rows = [leftRowItem, centerRowItem, rightRowItem]
            var margin = Math.max(rowInset, barSlot.islandsShell ? barSlot.shellOuterMargin + barSlot.islandsPad : 5)
            var limit = Math.max(margin, width - margin)
            var gap = Math.max(2, barSlot.root.v2WidgetSpacing)
            for (var r = 0; r < rows.length; r++) {
                var row = rows[r]
                if (!row || !row.rep) continue
                for (var i = 0; i < row.rep.count; i++) {
                    var it = row.rep.itemAt(i)
                    if (!it || !it.hasContent || !it.autoShown || it.width < 1) continue
                    var base = row.x + it.x
                    var anchor = map[it.gid] === "center" && it.gid === barSlot.root.gidForId("clock")
                    var desired = anchor
                        ? Math.round(barSlot.width / 2 - island.x - (it.visualLeftEdge + it.visualRightEdge) / 2)
                        : (map[it.gid] !== undefined ? Number(map[it.gid]) * width : base)
                    if (!isFinite(desired)) desired = base
                    var entry = {gid: it.gid, base: base, wanted: desired, w: it.width, pos: 0}
                    entries.push(entry)
                    if (anchor) pinned = entry
                }
            }
            var total = Math.max(0, entries.length - 1) * gap
            for (var j = 0; j < entries.length; j++) total += entries[j].w
            if (total > limit - margin) return ({}) // use native narrow layout
            // RYOKU: exact clock centering
            // Reserve the actual visible clock's midpoint at the physical screen center.
            // Try the original order on either side, relocating only conflicting neighbors.
            if (pinned) {
                var target = pinned.wanted
                var remaining = entries.filter(function(e) { return e !== pinned })
                remaining.sort(function(a,b) { return a.wanted - b.wanted || a.base - b.base })
                var best = null
                if (target >= margin && target + pinned.w <= limit) {
                    for (var cut = 0; cut <= remaining.length; ++cut) {
                        var leftNeed = 0, rightNeed = 0
                        for (var q = 0; q < remaining.length; ++q) {
                            if (q < cut) leftNeed += remaining[q].w + gap
                            else rightNeed += remaining[q].w + gap
                        }
                        if (leftNeed > target - margin + 0.001
                            || rightNeed > limit - target - pinned.w + 0.001) continue
                        // Left side: pack backwards from the clock, then correct edge.
                        var pos = [], edge = target - gap
                        for (var l = cut - 1; l >= 0; --l) {
                            pos[l] = Math.min(remaining[l].wanted, edge - remaining[l].w)
                            edge = pos[l] - gap
                        }
                        edge = margin
                        for (var a = 0; a < cut; ++a) {
                            pos[a] = Math.max(pos[a], edge)
                            edge = pos[a] + remaining[a].w + gap
                        }
                        // Right side: pack forwards, then correct the outer edge.
                        edge = target + pinned.w + gap
                        for (var b = cut; b < remaining.length; ++b) {
                            pos[b] = Math.max(remaining[b].wanted, edge)
                            edge = pos[b] + remaining[b].w + gap
                        }
                        edge = limit
                        for (var c = remaining.length - 1; c >= cut; --c) {
                            pos[c] = Math.min(pos[c], edge - remaining[c].w)
                            edge = pos[c] - gap
                        }
                        var cost = 0
                        for (var d = 0; d < remaining.length; ++d)
                            cost += Math.abs(pos[d] - remaining[d].wanted)
                        if (!best || cost < best.cost) best = {cost:cost, pos:pos}
                    }
                }
                if (best) {
                    var centered = ({})
                    centered[pinned.gid] = Math.round(target - pinned.base)
                    for (var p = 0; p < remaining.length; ++p)
                        centered[remaining[p].gid] = Math.round(best.pos[p] - remaining[p].base)
                    return centered
                }
                // If a narrow screen has no feasible split, retain the collision-safe layout.
            }
            entries.sort(function(a,b) { return a.wanted - b.wanted || a.base - b.base })
            var cursor = margin
            for (var k = 0; k < entries.length; k++) {
                var e = entries[k]
                e.pos = Math.max(cursor, Math.min(e.wanted, limit - e.w))
                cursor = e.pos + e.w + gap
            }
            cursor = limit
            for (var k2 = entries.length - 1; k2 >= 0; k2--) {
                var e2 = entries[k2]
                e2.pos = Math.min(e2.pos, cursor - e2.w)
                cursor = e2.pos - gap
            }
            var out = ({})
            for (var k3 = 0; k3 < entries.length; k3++) out[entries[k3].gid] = Math.round(entries[k3].pos - entries[k3].base)
            return out
        }

        readonly property int rowMargin: 5
        // Islands clamp their pill to shellOuterMargin, so the row must start a
        // full pad inside it or the pill collapses onto its own content.
        readonly property int rowInset: barSlot.islandsShell
            ? barSlot.shellOuterMargin + barSlot.islandsPad
            : rowMargin
        readonly property real centerAvail: barSlot.compactShell
            ? Math.max(0, barSlot.width - 2 * barSlot.shellOuterMargin
                - 2 * fitPadding - leftRowItem.implicitWidth - rightRowItem.implicitWidth
                - 2 * fitRegionGap)
            : rightRowItem.x - (leftRowItem.x + leftRowItem.width) - 2 * centerGap
        readonly property real centerOtherBudgetWidth: {
            var sum = 0, visibleCount = 0
            for (var i = 0; i < centerRowItem.rep.count; i++) {
                var item = centerRowItem.rep.itemAt(i)
                if (!item || !item.hasContent) continue
                if (!groupVisibleAtStage(item.gid, narrowStage)) continue
                visibleCount++
                if (item.gid !== "G8") sum += item.budgetSlotWidth
            }
            return sum + Math.max(0, visibleCount - 1) * centerRowItem.spacing
        }
        // G8 may occupy any center slot after drag & drop. Reserve the other
        // center widgets first so its internal responsive stage sees real space.
        readonly property real g8AvailableWidth: Math.max(0, centerAvail - centerOtherBudgetWidth)
        // centered while space allows; clamped between the rows when squeezed.
        // If even the current G8 width cannot fit (max < min), fall back to the
        // screen-clamped ideal - the documented extreme case may overlap.
        // Anchor the clock itself, not the combined width of the center row.
        // Growing a neighboring CAVA must not drag the clock sideways.
        readonly property real centerClockOffset: {
            for (var k = 0; k < centerRowItem.rep.count; k++) {
                var it = centerRowItem.rep.itemAt(k)
                if (it && it.gid === "G8" && it.contentItem && it.hasContent) {
                    var caret = Number(it.contentItem.dashboardCaretX)
                    if (Number.isFinite(caret)) return it.x + it.pad + caret
                }
            }
            return -1
        }
        readonly property real idealCenterX: centerClockOffset >= 0
            ? Math.round(width / 2 - centerClockOffset)
            : Math.round((width - centerRowItem.width) / 2)
        readonly property real minCenterX: Math.round(leftRowItem.x + leftRowItem.width + centerGap)
        readonly property real maxCenterX: Math.round(rightRowItem.x - centerGap - centerRowItem.width)
        readonly property real centerTargetX: maxCenterX < minCenterX
            ? Math.max(4, Math.min(idealCenterX, width - centerRowItem.width - 4))
            : Math.max(minCenterX, Math.min(idealCenterX, maxCenterX))

        // ── side-row auto-compact (portrait/narrow) ──
        // Presentation-only stages that hide low-priority side groups when the bar
        // would otherwise overflow. Never touches root.mod* toggles, models, order
        // or slot persistence. Budgets are summed from stage-independent budgetSlotWidth
        // values - never from the collapsed row widths - so hiding a group cannot
        // feed back into its own decision (same anti-flutter rule as the G8 stage).
        property int narrowStage: 0            // 0 normal · 1 compact · 2 portrait · 3 emergency
        property real g8FloorWidth: 80         // published by G8: its clock-only minimal width
        function groupVisibleAtStage(gid, stage) {
            if (gid === "G8") return true                                        // clock has its own stages
            if (stage <= 0) return true
            if (stage === 1) return ["G9", "G10"].indexOf(gid) < 0         // drop MPRIS · Quick
            if (stage === 2) return ["G4", "G9", "G10", "G17", "G18"].indexOf(gid) < 0   // also MEM · GPU · HDD
            return ["G1", "G2", "G6", "G8", "G11", "G14"].indexOf(gid) >= 0      // emergency allowlist
        }
        function sideNaturalWidth(row, stage) {
            var sum = 0, n = 0
            for (var k = 0; k < row.rep.count; k++) {
                var it = row.rep.itemAt(k)
                if (!it || !it.hasContent) continue
                if (!groupVisibleAtStage(it.gid, stage)) continue
                sum += it.budgetSlotWidth; n++
            }
            return sum + Math.max(0, n - 1) * row.spacing
        }
        function centerFloorWidth(stage) {
            var sum = 0, n = 0
            for (var k = 0; k < centerRowItem.rep.count; k++) {
                var it = centerRowItem.rep.itemAt(k)
                if (!it || !it.hasContent) continue
                if (!groupVisibleAtStage(it.gid, stage)) continue
                sum += it.gid === "G8" ? g8FloorWidth : it.budgetSlotWidth
                n++
            }
            return sum + Math.max(0, n - 1) * centerRowItem.spacing
        }
        function narrowCandidateWidth(stage) {
            // side rows + minimal viable center row + margins + center gaps
            return sideNaturalWidth(leftRowItem, stage) + sideNaturalWidth(rightRowItem, stage)
                 + centerFloorWidth(stage)
                 + (barSlot.compactShell
                    ? 2 * fitRegionGap + 2 * fitPadding
                    : 2 * centerGap + 2 * rowMargin)
        }
        function updateNarrowStage() {
            // Fit/Notch compare against the available SCREEN width, never their
            // own content-driven width. Otherwise hiding a group would shrink
            // the measurement that decided to hide it and create a feedback loop.
            var s = narrowStage
            var W = barSlot.compactShell
                ? barSlot.width - 2 * barSlot.shellOuterMargin
                : island.width
            if (W < 1) return                              // no layout yet
            // downshift while the CURRENT stage no longer fits (24px slack)…
            if (s === 0 && narrowCandidateWidth(0) + 24 > W) s = 1
            if (s === 1 && narrowCandidateWidth(1) + 24 > W) s = 2
            if (s === 2 && narrowCandidateWidth(2) + 24 > W) s = 3
            // …upshift only when the NEXT-LARGER stage fits with 48px slack,
            // measured against that stage's own candidate width.
            if (s === 3 && narrowCandidateWidth(2) + 48 <= W) s = 2
            if (s === 2 && narrowCandidateWidth(1) + 48 <= W) s = 1
            if (s === 1 && narrowCandidateWidth(0) + 48 <= W) s = 0
            if (s !== narrowStage) narrowStage = s
        }
        function scheduleNarrowUpdate() { narrowTimer.restart() }
        Timer { id: narrowTimer; interval: 80; repeat: false; onTriggered: island.updateNarrowStage() }
        onWidthChanged: scheduleNarrowUpdate()
        onG8FloorWidthChanged: scheduleNarrowUpdate()
        Connections {
            target: barSlot.root
            function onBarShellStyleChanged() { island.scheduleNarrowUpdate() }
        }

        // One entry per contiguous run of widgets, split wherever a separator is
        // set, so a separated widget becomes its own island.
        // The divider follows visual order (including free-position translations).
        // Geometry is read-only: it never feeds back into the slot width/packing.
        readonly property var telemetryDividerXs: {
            var rows = [leftRowItem, centerRowItem, rightRowItem]
            var items = []
            for (var r = 0; r < rows.length; r++) {
                var row = rows[r]
                if (!row || !row.rep) continue
                for (var i = 0; i < row.rep.count; i++) {
                    var it = row.rep.itemAt(i)
                    if (!it || !it.hasContent || !it.autoShown || it.width <= 0.5) continue
                    var base = row.x + it.x + it.freeShift
                    items.push({left: base + it.visualLeftEdge,
                                right: base + it.visualRightEdge,
                                family: barSlot.telemetryFamily(it.gid)})
                }
            }
            return barSlot.telemetryDividers(items, Math.max(48, barSlot.root.v2WidgetSpacing + 32))
        }
        Repeater {
            model: island.telemetryDividerXs
            delegate: Rectangle {
                required property var modelData
                x: modelData
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 14
                color: barSlot.root.sep
                z: 8
            }
        }

        readonly property var islandRuns: {
            if (barSlot.freePlacement && Object.keys(barSlot.root.freePositions || ({})).length) {
                void(island.freeOffsets)
                var movedRows = [leftRowItem, centerRowItem, rightRowItem]
                var visual = []
                for (var ri = 0; ri < movedRows.length; ri++) {
                    var rr = movedRows[ri]
                    if (!rr || !rr.rep) continue
                    for (var vi = 0; vi < rr.rep.count; vi++) {
                        var vv = rr.rep.itemAt(vi)
                        if (!vv || !vv.hasContent || !vv.autoShown) continue
                        var vx = rr.x + vv.x + vv.freeShift
                        visual.push({a: vx + vv.visualLeftEdge, b: vx + vv.visualRightEdge,
                                     edge: vx + vv.width, begin: vx, sep: vv.sepOn, lane: ri})
                    }
                }
                visual.sort(function(a,b) { return a.a - b.a })
                var result = [], last = null
                for (var vi2 = 0; vi2 < visual.length; vi2++) {
                    var v = visual[vi2]
                    if (!last || last.sep || v.lane !== last.lane || v.begin - last.edge > barSlot.root.v2WidgetSpacing + 8)
                        result.push({a:v.a, b:v.b})
                    else result[result.length-1].b = Math.max(result[result.length-1].b, v.b)
                    last = v
                }
                return result
            }
            void(barSlot.root.barSeps)
            var rows = [leftRowItem, centerRowItem, rightRowItem]
            var runs = []
            for (var r = 0; r < rows.length; r++) {
                var row = rows[r]
                if (!row) continue
                void(row.x); void(row.implicitWidth)
                var rep = row.rep
                if (!rep) continue
                var start = -1, end = -1
                for (var k = 0; k < rep.count; k++) {
                    var it = rep.itemAt(k)
                    if (!it) continue
                    void(it.x); void(it.width); void(it.sepOn)
                    if (!it.hasContent || !it.autoShown) continue
                    if (start < 0) start = row.x + it.x + it.visualLeftEdge
                    end = row.x + it.x + it.visualRightEdge
                    if (it.sepOn) { runs.push({ a: start, b: end }); start = -1 }
                }
                if (start >= 0) runs.push({ a: start, b: end })
            }
            // Plugins now ride the gid rows above, so their pills are already in
            // runs; no separate plugin run is needed.
            return runs
        }
        // The rendered pill rectangles in island coords: islandRuns extended by
        // islandsPad and clamped exactly as the pill Repeater below draws them,
        // sorted L->R. The reactor consumes these so its gap channels are the real
        // gaps between the real islands and its stream attaches to every pill edge.
        readonly property var pillRects: {
            if (!barSlot.islandsShell) return []
            var rs = island.islandRuns
            var out = []
            for (var i = 0; i < rs.length; i++) {
                if (!(rs[i].b - rs[i].a > 0.5)) continue
                var xL = Math.max(barSlot.shellOuterMargin, rs[i].a - barSlot.islandsPad)
                var xR = Math.min(island.width - barSlot.shellOuterMargin, rs[i].b + barSlot.islandsPad)
                if (xR - xL > 0.5) out.push({ x: xL, w: xR - xL })
            }
            out.sort(function(p, q) { return p.x - q.x })
            return out
        }
        // ── islands form: one rounded pill per widget run ──
        // Only rendered for barShellStyle "islands"; the continuous surface fills
        // are hidden in that mode. The reactor stream (ReactorLayer, z:1) still
        // flows through the gaps between the pills, exactly as the old split bar.
        Repeater {
            model: barSlot.islandsShell ? island.islandRuns : []
            delegate: Rectangle {
                required property var modelData
                readonly property int islandsPad: barSlot.islandsPad
                readonly property real rawLeft: modelData ? modelData.a - islandsPad : 0
                readonly property real rawRight: modelData ? modelData.b + islandsPad : 0
                visible: modelData && (modelData.b - modelData.a) > 0.5
                x: Math.max(barSlot.shellOuterMargin, rawLeft)
                y: 0
                width: Math.max(0,
                    Math.min(island.width - barSlot.shellOuterMargin, rawRight) - x)
                height: island.height
                radius: barSlot.root.barCornerRadius
                color: barSlot.root.barBg
                border.color: barSlot.root.v2BarBorder
                border.width: barSlot.root.barBorderEnabled ? 1 : 0
                z: 0
                RectangularShadow {
                    anchors.fill: parent
                    radius: parent.radius
                    blur: barSlot.root.barShellShadowBlur
                    spread: 0
                    offset: Qt.vector2d(0, (barSlot.root.barPosition === "bottom" ? -1 : 1) * barSlot.root.barShellShadowOffset)
                    color: barSlot.root.barShellShadow
                    z: -1
                }
            }
        }

        // ── region models (physical L→R order) ──
        ListModel {
            id: leftModel
            ListElement { gid: "G1"; extra: false } ListElement { gid: "G2"; extra: false } ListElement { gid: "G3"; extra: false }
            ListElement { gid: ""; extra: false }   ListElement { gid: "G5"; extra: false } ListElement { gid: "G6"; extra: false }
            ListElement { gid: "G4"; extra: false } ListElement { gid: ""; extra: false }
            ListElement { gid: ""; extra: false }
        }
        ListModel { id: centerModel; ListElement { gid: "G8"; extra: false } }
        ListModel {
            id: rightModel
            ListElement { gid: "G9"; extra: false }  ListElement { gid: "G10"; extra: false } ListElement { gid: "G11"; extra: false }
            ListElement { gid: "G14"; extra: false } ListElement { gid: "G12"; extra: false } ListElement { gid: "G13"; extra: false }
            ListElement { gid: "G16"; extra: false } ListElement { gid: "G18"; extra: true }  ListElement { gid: "G17"; extra: true }
            ListElement { gid: "G15"; extra: true }  ListElement { gid: "G19"; extra: true }     ListElement { gid: ""; extra: true }
            ListElement { gid: ""; extra: true }
        }

        SlotRow {
            id: leftRowItem
            anchors.verticalCenter: parent.verticalCenter
            x: barSlot.compactShell ? island.fitPadding : island.rowInset
            rmodel: leftModel
            baseCount: barSlot.leftBaseSlotCount
            maxExtraCount: barSlot.leftExtraSlotLimit
        }
        SlotRow {
            id: centerRowItem
            // no centerIn: x is clamped between the side rows on narrow monitors
            anchors.verticalCenter: parent.verticalCenter
            x: barSlot.compactShell
                ? leftRowItem.x + leftRowItem.implicitWidth
                    + (leftRowItem.implicitWidth > 0.5 ? island.fitRegionGap : 0)
                : island.centerTargetX
            Behavior on x {
                enabled: !barSlot.compactShell && island.centerClockOffset < 0
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }
            rmodel: centerModel
            baseCount: barSlot.centerBaseSlotCount
            maxExtraCount: barSlot.centerExtraSlotLimit
        }
        SlotRow {
            id: rightRowItem
            anchors.verticalCenter: parent.verticalCenter
            x: barSlot.compactShell
                ? island.fitPadding
                    + leftRowItem.implicitWidth
                    + (leftRowItem.implicitWidth > 0.5 ? island.fitRegionGap : 0)
                    + centerRowItem.implicitWidth
                    + (centerRowItem.implicitWidth > 0.5 ? island.fitRegionGap : 0)
                : island.width - island.rowInset - implicitWidth
            rmodel: rightModel
            baseCount: barSlot.rightBaseSlotCount
            maxExtraCount: barSlot.rightExtraSlotLimit
        }
        // ── slot-aware panel X positions: publish per-screen anchors ──
        // find a group's slot and map its (frac·width) to window/screen X.
        function groupX(gid, frac) {
            var rows = [leftRowItem, centerRowItem, rightRowItem]
            for (var r = 0; r < rows.length; r++) {
                var row = rows[r]
                var rep = row.rep
                if (!rep) continue
                for (var k = 0; k < rep.count; k++) {
                    var it = rep.itemAt(k)
                    if (it && it.gid === gid) {
                        return island.x + row.x + it.x + it.freeShift + it.width * frac
                    }
                }
            }
            return 0
        }

        // Some composite groups contain several independent panel triggers.
        // Read their exact local center instead of pointing every panel at the
        // center of the entire group.
        function groupContentX(gid, propertyName, fallbackFrac) {
            var rows = [leftRowItem, centerRowItem, rightRowItem]
            for (var r = 0; r < rows.length; r++) {
                var row = rows[r]
                var rep = row.rep
                if (!rep) continue
                for (var k = 0; k < rep.count; k++) {
                    var it = rep.itemAt(k)
                    if (it && it.gid === gid && it.contentItem
                            && it.contentItem[propertyName] !== undefined) {
                        return island.x + row.x + it.x + it.freeShift + it.pad
                            + Number(it.contentItem[propertyName])
                    }
                }
            }
            return groupX(gid, fallbackFrac)
        }

        readonly property string panelScreenName: barSlot.screen ? barSlot.screen.name : ""
        readonly property var panelAnchors: {
            void(island.freeOffsets)
            void(island.width)
            void(island.x)
            void(leftRowItem.x); void(centerRowItem.x); void(rightRowItem.x)
            void(leftRowItem.width); void(centerRowItem.width); void(rightRowItem.width)
            return {
                tray:         island.groupX("G3",  0.0),
                trayCaret:    island.groupContentX("G3", "trayCaretX", 0.5),
                notif:        island.groupX("G22",  0.0),
                notifCaret:   island.groupContentX("G22", "notifCaretX", 0.5),
                quickActions: island.groupX("G10", 0.5),
                volume:       island.groupX("G6",  0.5),
                network:      island.groupX("G11", 0.5),
                battery:      island.groupX("G12", 0.5),
                memory:       island.groupX("G4",  0.5),
                cpu:          island.groupX("G5",  0.5),
                gpu:          island.groupX("G17", 0.5),
                thermal:      island.groupX("G16", 0.5),
                storage:      island.groupX("G18", 0.5),
                workspace:    island.groupX("G2",  0.5),
                bluetooth:    island.groupX("G15", 0.5),
                brightness:   island.groupX("G13", 0.5),
                power:        island.groupX("G14", 0.5),
                mpris:        island.groupX("G9",  0.5),
                dashboard:    island.groupContentX("G8", "dashboardCaretX", 0.5),
                launcher:     island.groupX("G1",  0.5)
            }
        }
        // every bar plugin's glyph centre, so its panel can sit under it.
        readonly property var pluginPanelAnchors: {
            void(island.freeOffsets)
            void(island.width); void(island.x)
            void(leftRowItem.x); void(centerRowItem.x); void(rightRowItem.x)
            void(leftRowItem.width); void(centerRowItem.width); void(rightRowItem.width)
            var out = {}
            var ids = barSlot.root.barPluginIds || []
            for (var i = 0; i < ids.length; i++) out["plugin:" + ids[i]] = island.groupX("P:" + ids[i], 0.5)
            return out
        }
        onPluginPanelAnchorsChanged: barSlot.root.publishBarAnchors(panelScreenName, Object.assign({}, panelAnchors, pluginPanelAnchors))
        onPanelAnchorsChanged: barSlot.root.publishBarAnchors(panelScreenName, Object.assign({}, panelAnchors, pluginPanelAnchors))
        Component.onCompleted: barSlot.root.publishBarAnchors(panelScreenName, Object.assign({}, panelAnchors, pluginPanelAnchors))


    }

    // The screen-facing edge is the final visual layer of the bar. Keeping this
    // separate from the filled surface lets ordinary widget fills remain simple
    // rounded rectangles while the connected indentation always stays visible.
    Item {
        id: foregroundEdgeBorder
        parent: frameLayer.rest
        transform: Translate { y: barSlot.hideShift }
        x: continuousBarSurface.x
        y: continuousBarSurface.y
        width: continuousBarSurface.width
        height: barSlot.root.v2BarHeight
        visible: barSlot.root.barBorderEnabled && !barSlot.islandsShell
        z: 3

        Rectangle {
            x: edgeBorder.endInset
            y: barSlot.root.barPosition === "bottom" ? 0 : foregroundEdgeBorder.height - 1
            width: edgeBorder.curvedInsetRendering
                ? Math.max(0, edgeBorder.curvedInsetPixel - 12 - x)
                : Math.max(0, parent.width - edgeBorder.endInset - x)
            height: 1
            color: barSlot.root.v2BarBorder
        }

        Rectangle {
            visible: edgeBorder.curvedInsetRendering
            x: Math.max(edgeBorder.endInset, Math.min(parent.width - edgeBorder.endInset,
                edgeBorder.curvedInsetPixel + 12))
            y: barSlot.root.barPosition === "bottom" ? 0 : foregroundEdgeBorder.height - 1
            width: Math.max(0, parent.width - edgeBorder.endInset - x)
            height: 1
            color: barSlot.root.v2BarBorder
        }

        ConnectedBarInset {
            root: barSlot.root
            reveal: edgeBorder.curvedInsetReveal
            visible: edgeBorder.curvedInsetRendering
            x: edgeBorder.curvedInsetPixel - width / 2
            y: barSlot.root.barPosition === "bottom"
                ? 0
                : foregroundEdgeBorder.height - height
        }
    }
}
