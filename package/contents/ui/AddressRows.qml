import QtQuick
import QtQuick.Layouts

// A device's addresses, each with a button that copies it.
ColumnLayout {
    id: addresses

    property string ipv4
    property string ipv6
    property string dnsName

    Layout.fillWidth: true
    spacing: 0

    DetailRow {
        label: i18nc("@label", "IPv4")
        value: addresses.ipv4
        copyText: i18nc("@action:button", "Copy IPv4 address")
    }
    DetailRow {
        label: i18nc("@label", "IPv6")
        value: addresses.ipv6
        copyText: i18nc("@action:button", "Copy IPv6 address")
    }
    DetailRow {
        label: i18nc("@label", "DNS name")
        value: addresses.dnsName
        copyText: i18nc("@action:button", "Copy DNS name")
    }
}
