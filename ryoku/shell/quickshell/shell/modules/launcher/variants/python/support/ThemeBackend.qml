pragma Singleton
import QtQuick
import shell.services as Shell
import Ryoku.Ui.Singletons as Ui
QtObject {
    readonly property color dockLauncherBase: Ui.Tokens.paper
    readonly property color dockLauncherText: Shell.Theme.inkOn(dockLauncherBase, Ui.Tokens.ink, 4.5)
    readonly property color dockLauncherSubtext0: Shell.Theme.inkOn(dockLauncherBase, Ui.Tokens.inkDim, 4.5)
    readonly property color dockLauncherSurface0: Ui.Tokens.paperLift
    readonly property color dockLauncherSurface2: Shell.Theme.surfaceContainerHighest
    readonly property color dockLauncherAccent: Shell.Theme.inkOn(dockLauncherBase, Ui.Tokens.sun, 3.0)
    readonly property color dockLauncherOnAccent: Shell.Theme.inkOn(dockLauncherAccent, dockLauncherText, 4.5)
    readonly property color surface0: dockLauncherSurface0
    readonly property color surface1: Shell.Theme.surfaceContainerHigh
    readonly property color surface2: dockLauncherSurface2
    readonly property color text: dockLauncherText
    readonly property color subtext0: dockLauncherSubtext0
    readonly property color blue: dockLauncherAccent
    readonly property color crust: dockLauncherBase
    readonly property color red: Shell.Theme.error
    readonly property color peach: Ui.Tokens.sun
    readonly property bool liquidGlass: false
    readonly property int borderRadius: Math.max(0, Number(Shell.Config.qsbar?.barCornerRadius ?? 8))
    readonly property string iconFont: "JetBrainsMono Nerd Font Mono"
    readonly property string fontFamily: /Nerd Font|\bNF[MP]?\b/.test(Shell.Config.fontFamily || "") ? Shell.Config.fontFamily : "JetBrainsMono Nerd Font"
}
