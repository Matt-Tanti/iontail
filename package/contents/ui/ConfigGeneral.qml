import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

// Iontail's settings page. Plasma loads and saves each cfg_ property as the
// setting of the same name.
KCM.SimpleKCM {
    id: page

    property int cfg_openTab
    property alias cfg_middleClickToggles: middleClick.checked
    property alias cfg_exitNodeDot: exitNodeDot.checked
    // Settings kept by the widget itself, declared only because Plasma passes
    // every setting to the page.
    property var cfg_lastTab
    property var cfg_collapsedSections
    property var cfg_sshLogins

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: openTab

            Kirigami.FormData.label: i18nc("@label:listbox", "Open on:")
            Accessible.name: i18nc("@label:listbox", "Open on")
            // The first entry, the last tab used, is -1 in the setting.
            model: [
                i18nc("@item:inlistbox", "The last tab used"),
                i18nc("@item:inlistbox", "Devices"),
                i18nc("@item:inlistbox", "Exit nodes"),
                i18nc("@item:inlistbox", "This device"),
                i18nc("@item:inlistbox", "Sharing"),
            ]
            // Out of range, as the popup does: the last tab used, or the last tab.
            currentIndex: Math.max(0, Math.min(page.cfg_openTab + 1, count - 1))
            onActivated: index => page.cfg_openTab = index - 1
        }

        QQC2.CheckBox {
            id: middleClick

            Kirigami.FormData.label: i18nc("@label", "Icon:")
            text: i18nc("@option:check", "Middle-click turns Tailscale on or off")
        }

        QQC2.CheckBox {
            id: exitNodeDot

            text: i18nc("@option:check", "Turn the dot blue while an exit node is in use")
        }
    }
}
