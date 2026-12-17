pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.extras as PlasmaExtras

// A scrolling list in sections, each under a header that collapses it; which
// sections are collapsed is remembered. Rows are plain values kept in a model
// that is updated in place, so the list keeps its scroll position as they
// change, and a row can't outlive what it shows.
TabScrollView {
    id: sectioned

    // [{id, title, rows}], in order; a section without rows is left out.
    property var sections: []
    // A row with every key and nothing in it: a collapsed section keeps one,
    // hidden, so that its header stays. The delegate must give it no height.
    required property var blankRow
    // While searching, collapsed sections show their matches, and headers ignore clicks.
    property bool searching: false
    property alias delegate: list.delegate
    // The key that picks a row's delegate, when rows come in kinds: a row whose
    // kind changes is replaced rather than updated, because Qt before 6.7.1 keeps
    // the delegate it had.
    property string delegateRole: ""
    // What scrolls in above the first section; it is given the list's width.
    property alias header: list.header
    property alias placeholderText: placeholder.text
    property alias placeholderIcon: placeholder.iconName

    readonly property var collapsed: Array.from(Plasmoid.configuration.collapsedSections)
    readonly property var rows: {
        const rows = [];
        for (const section of sections) {
            if (collapsed.includes(section.id) && !searching) {
                if (section.rows.length > 0) {
                    rows.push(Object.assign({}, blankRow, {section: section.id}));
                }
            } else {
                section.rows.forEach(row => rows.push(Object.assign({}, row, {section: section.id})));
            }
        }
        return rows;
    }

    function toggle(id) {
        Plasmoid.configuration.collapsedSections = collapsed.includes(id)
            ? collapsed.filter(other => other !== id)
            : collapsed.concat(id);
        // Collapsing from the header stuck at the top would scroll that header out of view.
        Qt.callLater(() => {
            const first = rows.findIndex(row => row.section === id);
            const item = list.itemAtIndex(first);
            if (item && item.y < list.contentY) {
                list.positionViewAtIndex(first, ListView.Beginning);
            }
        });
    }

    // Scrolls a row fully into view, below the header stuck at the top; of a row
    // taller than the list, the start, or the end if `atEnd`. Call it once the row
    // has its new height: the list measures itself only on its next layout, so
    // that is forced first.
    function reveal(item, index, atEnd) {
        list.forceLayout();
        // The last row scrolls to the very end, so its padding shows too.
        if (index === list.count - 1) {
            list.positionViewAtEnd();
        } else {
            list.positionViewAtIndex(index, ListView.Contain);
        }
        const header = Kirigami.Units.gridUnit * 2;
        if (item.y < list.contentY + header) {
            list.contentY = Math.max(list.originY, item.y - header);
        }
        if (atEnd) {
            list.contentY = Math.max(list.contentY, item.y + item.height - list.height);
        }
    }

    function sync() {
        rows.forEach((row, index) => {
            if (index >= rowModel.count) {
                rowModel.append(row);
            } else if (delegateRole !== "" && rowModel.get(index)[delegateRole] !== row[delegateRole]) {
                rowModel.remove(index);
                rowModel.insert(index, row);
            } else {
                rowModel.set(index, row);
            }
        });
        if (rowModel.count > rows.length) {
            rowModel.remove(rows.length, rowModel.count - rows.length);
        }
    }

    onRowsChanged: sync()
    Component.onCompleted: sync()

    ListView {
        id: list

        model: ListModel {
            id: rowModel
        }

        section.property: "section"
        section.labelPositioning: ViewSection.InlineLabels | ViewSection.CurrentLabelAtStart
        section.delegate: SectionHeader {
            id: header

            required property string section

            width: list.width
            text: sectioned.sections.find(group => group.id === section)?.title ?? ""
            collapsed: sectioned.collapsed.includes(section) && !sectioned.searching
            stuck: y <= list.contentY
            // Ignoring the click while searching, rather than disabling the header,
            // keeps the click from reaching the row underneath.
            onClicked: {
                if (!sectioned.searching) {
                    sectioned.toggle(header.section);
                }
            }
        }

        PlasmaExtras.PlaceholderMessage {
            id: placeholder
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 4
            visible: list.count === 0
        }
    }
}
