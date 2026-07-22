import QtQuick
import QtQuick.Controls
import qs.Common
import qs.Services
import qs.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "dmsDisplayMirror"

    StyledText {
        width: parent.width
        text: "Display Mirror & Niri Manager Settings"
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Bold
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        text: "Configura las opciones de duplicación y gestión de pantallas para Niri"
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    StyledRect {
        width: parent.width
        height: refreshColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: refreshColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            StyledText {
                text: "Detección de Monitores"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            ToggleSetting {
                settingKey: "autoRefresh"
                label: "Refresco Automático"
                description: "Actualizar la lista de pantallas automáticamente"
                defaultValue: false
            }

            StringSetting {
                settingKey: "refreshInterval"
                label: "Intervalo de Refresco (segundos)"
                description: "Frecuencia con la que se comprueba el estado de los monitores"
                placeholder: "10"
                defaultValue: "10"
            }
        }
    }
}
