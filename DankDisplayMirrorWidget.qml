import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Widgets
import qs.Modules.Plugins
import qs.Modules.Settings.DisplayConfig

PluginComponent {
    id: root

    layerNamespacePlugin: "dmsDisplayMirror"
    pluginId: "dmsDisplayMirror"

    property bool autoRefresh: pluginData.autoRefresh ?? false
    property int refreshInterval: pluginData.refreshInterval || 10

    property var outputList: []
    property int connectedCount: 0
    property string activePreset: "extend"
    property bool wlMirrorInstalled: false
    property bool isMirroringActive: false

    // Selection properties for mirroring
    property string selectedSource: ""
    property string selectedTarget: ""

    // DMS Display Profiles Integration
    readonly property var dmsProfilesMap: DisplayConfigState.validatedProfiles || ({})
    readonly property var dmsProfilesList: {
        const res = [];
        for (const id in dmsProfilesMap) {
            if (dmsProfilesMap[id].name) {
                res.push({
                    id: id,
                    name: dmsProfilesMap[id].name
                });
            }
        }
        return res;
    }
    readonly property bool dmsAutoMode: SettingsData.displayProfileAutoSelect
    readonly property string dmsActiveProfileId: SettingsData.getActiveDisplayProfile(CompositorService.compositor)

    // Control Center tile & drawer properties
    ccWidgetIcon: "screen_share"
    ccWidgetPrimaryText: "Display Mirror"
    ccWidgetSecondaryText: isMirroringActive ? ("Espejo: " + selectedSource) : (connectedCount + (connectedCount === 1 ? " pantalla" : " pantallas"))
    ccWidgetIsActive: isMirroringActive || connectedCount > 1
    ccDetailHeight: Math.min(480, Math.max(280, root.outputList.length * 75 + root.dmsProfilesList.length * 50 + 200))

    onCcWidgetToggled: {
        if (root.activePreset === "extend") {
            runAction("mirror_wl", selectedSource, selectedTarget);
        } else {
            runAction("extend");
        }
    }

    Component.onCompleted: {
        checkWlMirrorInstalled();
    }

    function checkWlMirrorInstalled() {
        wlMirrorCheckProcess.running = true;
    }

    Process {
        id: wlMirrorCheckProcess
        command: ["sh", "-c", "command -v wl-mirror"]
        running: false
        onExited: (code) => {
            root.wlMirrorInstalled = (code === 0);
        }
    }

    Process {
        id: statusCheck
        command: ["/home/kifuel/.config/DankMaterialShell/plugins/dms-display-mirror/niri-helper.sh", "status"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(this.text);
                    let list = [];
                    let count = 0;
                    let firstInt = "";
                    let firstExt = "";
                    for (let key in parsed) {
                        count++;
                        let item = parsed[key];
                        if (key.startsWith("eDP") || key.startsWith("LVDS") || key.startsWith("builtin")) {
                            if (!firstInt) firstInt = key;
                        } else {
                            if (!firstExt) firstExt = key;
                        }
                        list.push({
                            name: key,
                            make: item.make || "Desconocido",
                            model: item.model || key,
                            isEnabled: item.logical !== null,
                            scale: item.logical ? item.logical.scale : 1.0,
                            modeText: (item.modes && item.modes.length > 0) 
                                ? (item.modes[0].width + "x" + item.modes[0].height + " @" + Math.round(item.modes[0].refresh_rate / 1000) + "Hz") 
                                : "Modo auto",
                            posX: item.logical ? item.logical.x : 0,
                            posY: item.logical ? item.logical.y : 0
                        });
                    }
                    root.outputList = list;
                    root.connectedCount = count;
                    if (!root.selectedSource) root.selectedSource = firstInt || (list[0] ? list[0].name : "");
                    if (!root.selectedTarget) root.selectedTarget = firstExt || (list[1] ? list[1].name : (list[0] ? list[0].name : ""));
                } catch (e) {
                    console.log("Error parsing niri outputs:", e);
                }
                statusCheck.running = false;
            }
        }
    }

    Timer {
        interval: root.refreshInterval * 1000
        running: root.autoRefresh
        repeat: true
        onTriggered: {
            if (!statusCheck.running) statusCheck.running = true;
        }
    }

    Process {
        id: actionRunner
        property string pendingAction: ""
        onExited: code => {
            if (code === 0) {
                statusCheck.running = true;
                if (pendingAction === "extend") {
                    root.activePreset = "extend";
                    root.isMirroringActive = false;
                    ToastService.showInfo("Pantallas Extendidas");
                } else if (pendingAction === "mirror_wl") {
                    root.activePreset = "mirror";
                    root.isMirroringActive = true;
                    if (root.wlMirrorInstalled) {
                        ToastService.showInfo("Duplicando " + root.selectedSource + " en " + root.selectedTarget);
                    } else {
                        ToastService.showError("wl-mirror no instalado. Ejecuta: sudo pacman -S wl-mirror");
                    }
                } else if (pendingAction === "stop_wl") {
                    root.isMirroringActive = false;
                    ToastService.showInfo("Duplicación detenida");
                } else if (pendingAction === "internal") {
                    root.activePreset = "internal";
                    root.isMirroringActive = false;
                    ToastService.showInfo("Solo Pantalla Laptop");
                } else if (pendingAction === "external") {
                    root.activePreset = "external";
                    root.isMirroringActive = false;
                    ToastService.showInfo("Solo Pantalla Externa");
                } else {
                    ToastService.showInfo("Configuración Actualizada");
                }
            } else {
                ToastService.showError("Error al actualizar la pantalla");
            }
            pendingAction = "";
        }
    }

    function runAction(action, arg2, arg3) {
        if (actionRunner.running) return;
        actionRunner.pendingAction = action;
        let cmd = ["/home/kifuel/.config/DankMaterialShell/plugins/dms-display-mirror/niri-helper.sh", action];
        if (arg2) cmd.push(arg2);
        if (arg3) cmd.push(String(arg3));
        actionRunner.command = cmd;
        actionRunner.running = true;
    }

    // Top Bar Horizontal Pill
    horizontalBarPill: Component {
        Row {
            spacing: Theme.spacingXS
            DankIcon {
                name: "screen_share"
                size: root.iconSize
                color: root.isMirroringActive || root.connectedCount > 1 ? Theme.primary : Theme.surfaceText
                anchors.verticalCenter: parent.verticalCenter
            }
            StyledText {
                text: root.isMirroringActive ? ("Espejo: " + root.selectedSource) : (root.connectedCount + (root.connectedCount === 1 ? " Pantalla" : " Pantallas"))
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.surfaceText
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    // Top Bar Vertical Pill
    verticalBarPill: Component {
        Column {
            spacing: Theme.spacingXXS
            DankIcon {
                name: "screen_share"
                size: root.iconSize
                color: root.isMirroringActive || root.connectedCount > 1 ? Theme.primary : Theme.surfaceText
                anchors.horizontalCenter: parent.horizontalCenter
            }
            StyledText {
                text: root.connectedCount.toString()
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.surfaceText
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }

    // Popout Content for Top Bar Pill click
    popoutContent: Component {
        PopoutComponent {
            id: popoutColumn

            Item {
                width: parent.width
                implicitHeight: mainLayout.implicitHeight + Theme.spacingL * 2

                ColumnLayout {
                    id: mainLayout
                    x: Theme.spacingL
                    y: Theme.spacingL
                    width: parent.width - Theme.spacingL * 2
                    spacing: Theme.spacingL

                    // Header
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spacingM

                        DankIcon {
                            name: "screen_share"
                            size: Theme.iconSizeLarge
                            color: Theme.primary
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            StyledText {
                                text: "Gestor de Pantallas y Mirroring"
                                font.pixelSize: Theme.fontSizeLarge
                                font.weight: Font.Bold
                            }

                            StyledText {
                                text: root.connectedCount + (root.connectedCount === 1 ? " pantalla detectada" : " pantallas detectadas")
                                font.pixelSize: Theme.fontSizeSmall
                                opacity: 0.7
                            }
                        }

                        DankActionButton {
                            iconName: "refresh"
                            onClicked: {
                                root.checkWlMirrorInstalled();
                                if (!statusCheck.running) statusCheck.running = true;
                            }
                        }

                        DankActionButton {
                            iconName: "close"
                            onClicked: root.closePopout()
                        }
                    }

                    // Banner warning if wl-mirror is missing
                    StyledRect {
                        Layout.fillWidth: true
                        implicitHeight: missingWlCol.implicitHeight + Theme.spacingM * 2
                        color: Theme.errorContainer || Theme.surfaceContainerHighest
                        radius: Theme.cornerRadius
                        visible: !root.wlMirrorInstalled

                        ColumnLayout {
                            id: missingWlCol
                            anchors.fill: parent
                            anchors.margins: Theme.spacingM
                            spacing: Theme.spacingS

                            RowLayout {
                                spacing: Theme.spacingS
                                DankIcon {
                                    name: "warning"
                                    size: Theme.iconSize
                                    color: Theme.error
                                }
                                StyledText {
                                    text: "wl-mirror No Instalado"
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: Font.Bold
                                    color: Theme.error
                                }
                            }

                            StyledText {
                                text: "Para duplicar pantallas en Niri se requiere wl-mirror. Instálalo con:"
                                font.pixelSize: Theme.fontSizeSmall
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                            }

                            StyledRect {
                                Layout.fillWidth: true
                                implicitHeight: 32
                                color: Theme.surfaceContainerHigh
                                radius: Theme.cornerRadius

                                StyledText {
                                    anchors.centerIn: parent
                                    text: "sudo pacman -S wl-mirror"
                                    font.family: "monospace"
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Bold
                                    color: Theme.primary
                                }
                            }
                        }
                    }

                    // Section Title: Duplicar Pantalla (wl-mirror)
                    StyledText {
                        text: "Duplicar Pantalla (wl-mirror)"
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.DemiBold
                        color: Theme.primary
                    }

                    // Simple Card for Mirroring (Source -> Target -> Button)
                    StyledRect {
                        Layout.fillWidth: true
                        implicitHeight: mirrorCfgCol.implicitHeight + Theme.spacingM * 2
                        color: Theme.surfaceContainerHighest
                        radius: Theme.cornerRadius
                        border.width: 1
                        border.color: root.isMirroringActive ? Theme.primary : Theme.surfaceContainerHigh

                        ColumnLayout {
                            id: mirrorCfgCol
                            anchors.fill: parent
                            anchors.margins: Theme.spacingM
                            spacing: Theme.spacingM

                            // Source Output Picker
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Theme.spacingM

                                StyledText {
                                    text: "Origen:"
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Bold
                                    Layout.preferredWidth: 70
                                }

                                DankButtonGroup {
                                    model: root.outputList.map(o => o.name)
                                    currentIndex: {
                                        let idx = root.outputList.findIndex(o => o.name === root.selectedSource);
                                        return idx >= 0 ? idx : 0;
                                    }
                                    selectionMode: "single"
                                    Layout.fillWidth: true
                                    onSelectionChanged: (idx, selected) => {
                                        if (selected && root.outputList[idx]) {
                                            root.selectedSource = root.outputList[idx].name;
                                        }
                                    }
                                }
                            }

                            // Target Output Picker
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Theme.spacingM

                                StyledText {
                                    text: "Destino:"
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Bold
                                    Layout.preferredWidth: 70
                                }

                                DankButtonGroup {
                                    model: root.outputList.map(o => o.name)
                                    currentIndex: {
                                        let idx = root.outputList.findIndex(o => o.name === root.selectedTarget);
                                        return idx >= 0 ? idx : 0;
                                    }
                                    selectionMode: "single"
                                    Layout.fillWidth: true
                                    onSelectionChanged: (idx, selected) => {
                                        if (selected && root.outputList[idx]) {
                                            root.selectedTarget = root.outputList[idx].name;
                                        }
                                    }
                                }
                            }

                            // Action Button: Iniciar / Detener Espejo
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 42
                                radius: Theme.cornerRadius
                                color: root.isMirroringActive ? (Theme.errorContainer || Theme.error) : Theme.primaryContainer
                                border.color: root.isMirroringActive ? Theme.error : Theme.primary
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: Theme.spacingS

                                    DankIcon {
                                        name: root.isMirroringActive ? "stop" : "content_copy"
                                        size: Theme.iconSize
                                        color: root.isMirroringActive ? (Theme.onErrorContainer || Theme.surfaceText) : Theme.onPrimaryContainer
                                    }

                                    StyledText {
                                        text: root.isMirroringActive 
                                            ? ("Detener Espejo (" + root.selectedSource + " → " + root.selectedTarget + ")")
                                            : ("Duplicar (" + root.selectedSource + " → " + root.selectedTarget + ")")
                                        font.pixelSize: Theme.fontSizeMedium
                                        font.weight: Font.Bold
                                        color: root.isMirroringActive ? (Theme.onErrorContainer || Theme.surfaceText) : Theme.onPrimaryContainer
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.isMirroringActive) {
                                            root.runAction("stop_wl");
                                        } else {
                                            root.runAction("mirror_wl", root.selectedSource, root.selectedTarget);
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Section Title: Perfiles de Pantalla DMS
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spacingS

                        StyledText {
                            text: "Perfiles de Pantalla DMS"
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.DemiBold
                            color: Theme.primary
                            Layout.fillWidth: true
                        }

                        // Auto Toggle Button
                        Rectangle {
                            implicitWidth: autoTxt.implicitWidth + Theme.spacingM * 2
                            implicitHeight: 28
                            radius: 14
                            color: root.dmsAutoMode ? Theme.primaryContainer : Theme.surfaceContainerHighest
                            border.color: root.dmsAutoMode ? Theme.primary : Theme.surfaceContainerHigh
                            border.width: 1

                            StyledText {
                                id: autoTxt
                                anchors.centerIn: parent
                                text: "Auto"
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                color: root.dmsAutoMode ? Theme.onPrimaryContainer : Theme.surfaceText
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    SettingsData.displayProfileAutoSelect = !root.dmsAutoMode;
                                    if (!SettingsData.displayProfileAutoSelect) {
                                        SettingsData.setActiveDisplayProfile(CompositorService.compositor, "");
                                    }
                                    SettingsData.saveSettings();
                                    if (SettingsData.displayProfileAutoSelect) {
                                        DisplayConfigState.applyAutoConfig();
                                    }
                                }
                            }
                        }

                        DankActionButton {
                            iconName: "settings"
                            onClicked: {
                                PopoutService.closeControlCenter();
                                PopoutService.openSettingsWithTab("displays");
                            }
                        }
                    }

                    // Empty state if no DMS profiles
                    StyledRect {
                        Layout.fillWidth: true
                        implicitHeight: 46
                        color: Theme.surfaceContainerHighest
                        radius: Theme.cornerRadius
                        visible: root.dmsProfilesList.length === 0

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: Theme.spacingM
                            spacing: Theme.spacingS

                            DankIcon {
                                name: "info"
                                size: Theme.iconSize
                                color: Theme.surfaceVariantText
                            }

                            StyledText {
                                text: "No hay perfiles de DMS guardados. Créalos en Ajustes > Pantallas."
                                font.pixelSize: Theme.fontSizeSmall
                                opacity: 0.8
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    // DMS Profiles list repeater
                    Repeater {
                        model: root.dmsProfilesList

                        StyledRect {
                            Layout.fillWidth: true
                            implicitHeight: 44
                            color: (modelData.id === root.dmsActiveProfileId && !root.dmsAutoMode) ? Theme.primaryContainer : Theme.surfaceContainerHighest
                            radius: Theme.cornerRadius
                            border.width: (modelData.id === root.dmsActiveProfileId && !root.dmsAutoMode) ? 2 : 1
                            border.color: (modelData.id === root.dmsActiveProfileId && !root.dmsAutoMode) ? Theme.primary : Theme.surfaceContainerHigh

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: Theme.spacingM
                                spacing: Theme.spacingS

                                DankIcon {
                                    name: "palette"
                                    size: Theme.iconSize
                                    color: (modelData.id === root.dmsActiveProfileId && !root.dmsAutoMode) ? Theme.primary : Theme.surfaceVariantText
                                }

                                StyledText {
                                    text: modelData.name
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: Font.SemiBold
                                    color: (modelData.id === root.dmsActiveProfileId && !root.dmsAutoMode) ? Theme.onPrimaryContainer : Theme.surfaceText
                                    Layout.fillWidth: true
                                }

                                StyledText {
                                    text: "Activo"
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Bold
                                    color: Theme.primary
                                    visible: modelData.id === root.dmsActiveProfileId && !root.dmsAutoMode
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                enabled: !root.dmsAutoMode
                                onClicked: {
                                    DisplayConfigState.activateProfile(modelData.id);
                                    ToastService.showInfo("Perfil activado: " + modelData.name);
                                }
                            }
                        }
                    }

                    // Presets Title
                    StyledText {
                        text: "Disposición Rápida de Pantallas (Niri)"
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.DemiBold
                        color: Theme.primary
                    }

                    // Preset Cards Grid (2x2)
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: Theme.spacingM
                        rowSpacing: Theme.spacingM

                        // Card 1: Extender
                        StyledRect {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 60
                            color: root.activePreset === "extend" && !root.isMirroringActive ? Theme.primaryContainer : Theme.surfaceContainerHighest
                            radius: Theme.cornerRadius
                            border.width: root.activePreset === "extend" && !root.isMirroringActive ? 2 : 1
                            border.color: root.activePreset === "extend" && !root.isMirroringActive ? Theme.primary : Theme.surfaceContainerHigh

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: Theme.spacingS

                                DankIcon {
                                    name: "screen_share"
                                    size: Theme.iconSize
                                    color: root.activePreset === "extend" && !root.isMirroringActive ? Theme.onPrimaryContainer : Theme.surfaceText
                                }

                                StyledText {
                                    text: "Extender"
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: Font.SemiBold
                                    color: root.activePreset === "extend" && !root.isMirroringActive ? Theme.onPrimaryContainer : Theme.surfaceText
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.runAction("extend")
                            }
                        }

                        // Card 2: Duplicar Rápido
                        StyledRect {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 60
                            color: root.isMirroringActive ? Theme.primaryContainer : Theme.surfaceContainerHighest
                            radius: Theme.cornerRadius
                            border.width: root.isMirroringActive ? 2 : 1
                            border.color: root.isMirroringActive ? Theme.primary : Theme.surfaceContainerHigh

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: Theme.spacingS

                                DankIcon {
                                    name: "content_copy"
                                    size: Theme.iconSize
                                    color: root.isMirroringActive ? Theme.onPrimaryContainer : Theme.surfaceText
                                }

                                StyledText {
                                    text: root.isMirroringActive ? "Detener Espejo" : "Duplicar Rápido"
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: Font.SemiBold
                                    color: root.isMirroringActive ? Theme.onPrimaryContainer : Theme.surfaceText
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.isMirroringActive) {
                                        root.runAction("stop_wl");
                                    } else {
                                        root.runAction("mirror_wl", root.selectedSource, root.selectedTarget);
                                    }
                                }
                            }
                        }

                        // Card 3: Solo Laptop
                        StyledRect {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 60
                            color: root.activePreset === "internal" ? Theme.primaryContainer : Theme.surfaceContainerHighest
                            radius: Theme.cornerRadius
                            border.width: root.activePreset === "internal" ? 2 : 1
                            border.color: root.activePreset === "internal" ? Theme.primary : Theme.surfaceContainerHigh

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: Theme.spacingS

                                DankIcon {
                                    name: "laptop"
                                    size: Theme.iconSize
                                    color: root.activePreset === "internal" ? Theme.onPrimaryContainer : Theme.surfaceText
                                }

                                StyledText {
                                    text: "Solo Laptop"
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: Font.SemiBold
                                    color: root.activePreset === "internal" ? Theme.onPrimaryContainer : Theme.surfaceText
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.runAction("internal")
                            }
                        }

                        // Card 4: Solo Externa
                        StyledRect {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 60
                            color: root.activePreset === "external" ? Theme.primaryContainer : Theme.surfaceContainerHighest
                            radius: Theme.cornerRadius
                            border.width: root.activePreset === "external" ? 2 : 1
                            border.color: root.activePreset === "external" ? Theme.primary : Theme.surfaceContainerHigh

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: Theme.spacingS

                                DankIcon {
                                    name: "tv"
                                    size: Theme.iconSize
                                    color: root.activePreset === "external" ? Theme.onPrimaryContainer : Theme.surfaceText
                                }

                                StyledText {
                                    text: "Solo Externa"
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: Font.SemiBold
                                    color: root.activePreset === "external" ? Theme.onPrimaryContainer : Theme.surfaceText
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.runAction("external")
                            }
                        }
                    }

                    // Section Title: Monitores Detectados
                    StyledText {
                        text: "Monitores Detectados y Escala"
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.DemiBold
                        color: Theme.primary
                        Layout.topMargin: Theme.spacingS
                    }

                    // Monitors list
                    Repeater {
                        model: root.outputList

                        StyledRect {
                            Layout.fillWidth: true
                            implicitHeight: 105
                            color: Theme.surfaceContainerHighest
                            radius: Theme.cornerRadius
                            border.width: 1
                            border.color: modelData.isEnabled ? Theme.primary : Theme.surfaceContainerHigh

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: Theme.spacingM
                                spacing: Theme.spacingS

                                // Header row (Name + Toggle)
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Theme.spacingS

                                    DankIcon {
                                        name: modelData.name.startsWith("eDP") ? "laptop" : "desktop_windows"
                                        size: Theme.iconSize
                                        color: modelData.isEnabled ? Theme.primary : Theme.surfaceVariantText
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        StyledText {
                                            text: modelData.name + " (" + modelData.make + ")"
                                            font.pixelSize: Theme.fontSizeMedium
                                            font.weight: Font.Bold
                                        }

                                        StyledText {
                                            text: modelData.modeText + (modelData.isEnabled ? " • Escala: " + modelData.scale + "x" : " • Apagado")
                                            font.pixelSize: Theme.fontSizeSmall
                                            opacity: 0.7
                                        }
                                    }

                                    DankToggle {
                                        checked: modelData.isEnabled
                                        onToggled: (checkedState) => {
                                            root.runAction("toggle", modelData.name);
                                        }
                                    }
                                }

                                // Quick Scale Selector Buttons
                                RowLayout {
                                    Layout.fillWidth: true
                                    visible: modelData.isEnabled
                                    spacing: Theme.spacingS

                                    StyledText {
                                        text: "Escala:"
                                        font.pixelSize: Theme.fontSizeSmall
                                        opacity: 0.8
                                    }

                                    DankButtonGroup {
                                        model: ["1.0x", "1.25x", "1.5x", "2.0x"]
                                        currentIndex: modelData.scale === 1.0 ? 0 : (modelData.scale === 1.25 ? 1 : (modelData.scale === 1.5 ? 2 : 3))
                                        selectionMode: "single"
                                        onSelectionChanged: (idx, selected) => {
                                            if (!selected) return;
                                            let scales = [1.0, 1.25, 1.5, 2.0];
                                            root.runAction("scale", modelData.name, scales[idx]);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    popoutWidth: 460
    popoutHeight: 640
}
