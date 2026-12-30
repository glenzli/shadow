pragma ComponentBehavior: Bound

import QtQuick

// The Library and comparison publish to different selection owners, but a
// review decision has the same binding and repeat policy in either view.
Item {
    id: root

    property var preferences: null
    property bool markingAllowed: false
    property bool likingAllowed: false
    signal flagRequested(string flag)
    signal ratingRequested(int rating)
    signal likeRequested()

    function dispatch(action) {
        switch (action) {
        case "pick": flagRequested("picked"); return
        case "reject": flagRequested("rejected"); return
        case "unflag": flagRequested("unflagged"); return
        case "like": likeRequested(); return
        default: ratingRequested(Number(action.charAt(action.length - 1)))
        }
    }

    Instantiator {
        model: ["pick", "reject", "unflag", "like",
                "rating0", "rating1", "rating2", "rating3", "rating4", "rating5"]

        delegate: Shortcut {
            required property string modelData
            sequences: root.preferences ? root.preferences.bindings[modelData] : []
            enabled: root.visible && (modelData === "like"
                ? root.likingAllowed : root.markingAllowed)
            autoRepeat: modelData !== "like"
            onActivated: root.dispatch(modelData)
        }
    }
}
