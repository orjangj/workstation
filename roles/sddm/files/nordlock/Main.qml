// Login screen laid out like ~/.config/hypr/hyprlock.conf: clock, date,
// password field and user name on a solid background.
// SDDM provides the context objects sddm, config, userModel, sessionModel
// and keyboard.
import QtQuick

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: config.background

    property string user: userModel.lastUser
    property int sessionIndex: sessionModel.lastIndex
    property var sessionNames: []
    property var userNames: []
    property bool busy: false
    property bool failed: false
    // SDDM lists no users (e.g. only network accounts): ask for the name instead
    readonly property bool manualUser: userNames.length === 0
    property var powerLabels: {
        var labels = [];
        if (sddm.canSuspend) labels.push("Suspend");
        if (sddm.canReboot) labels.push("Reboot");
        if (sddm.canPowerOff) labels.push("Power off");
        return labels;
    }

    function login() {
        var name = manualUser ? username.text : user;
        if (busy || name === "" || password.text === "")
            return;
        busy = true;
        failed = false;
        sddm.login(name, password.text, sessionIndex);
    }

    function selectUser(index) {
        user = userNames[index];
        failed = false;
        password.text = "";
        password.forceActiveFocus();
    }

    function cycleUser(step) {
        if (userNames.length < 2)
            return;
        var i = userNames.indexOf(user);
        selectUser((i + step + userNames.length) % userNames.length);
    }

    function closePickers() {
        sessionPicker.visible = false;
        userPicker.visible = false;
        powerPicker.visible = false;
        password.forceActiveFocus();
    }

    // The open list, or null; keys go to it while it is open
    function openPicker() {
        if (sessionPicker.visible) return sessionPicker;
        if (userPicker.visible) return userPicker;
        if (powerPicker.visible) return powerPicker;
        return null;
    }

    // Show one list (closing the others), or close it when it is already open
    function togglePicker(picker) {
        var show = !picker.visible;
        sessionPicker.visible = false;
        userPicker.visible = false;
        powerPicker.visible = false;
        picker.visible = show;
        password.forceActiveFocus();
    }

    function runPowerAction(label) {
        if (label === "Suspend") sddm.suspend();
        else if (label === "Reboot") sddm.reboot();
        else if (label === "Power off") sddm.powerOff();
    }

    // Round button in the password field's colors; the icon goes inside as a child
    component IconButton: Rectangle {
        id: iconButton
        property bool active: false
        default property alias icon: iconHolder.data
        signal clicked()
        width: 40
        height: 40
        radius: width / 2
        color: iconArea.containsMouse || active ? Qt.lighter(config.entryBackground, 1.25) : config.entryBackground
        border.width: 2
        border.color: config.entryBorder
        Item {
            id: iconHolder
            anchors.centerIn: parent
            width: 20
            height: 20
        }
        MouseArea {
            id: iconArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: iconButton.clicked()
        }
    }

    // Drop-up list of names; the current entry is drawn in the accent color.
    // Keyboard: move() shifts the highlight, pick() selects the highlighted entry.
    component PickerList: Rectangle {
        id: picker
        property var items: []
        property int current: -1
        property int highlighted: -1
        signal picked(int index)

        function move(step) {
            if (items.length > 0)
                highlighted = (highlighted + step + items.length) % items.length;
        }

        function pick() {
            if (highlighted < 0)
                return;
            visible = false;
            picked(highlighted);
        }

        // Start the highlight on the current entry, or the first one
        onVisibleChanged: if (visible) highlighted = current >= 0 ? current : 0
        visible: false
        width: 240
        height: pickerColumn.implicitHeight + 16
        radius: 16
        color: config.entryBackground
        border.width: 2
        border.color: config.entryBorder
        Column {
            id: pickerColumn
            anchors.centerIn: parent
            spacing: 2
            Repeater {
                model: picker.items
                Rectangle {
                    width: picker.width - 16
                    height: 32
                    radius: height / 2
                    color: itemArea.containsMouse || index === picker.highlighted
                           ? Qt.lighter(config.entryBackground, 1.3) : "transparent"
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 14
                        text: modelData
                        color: index === picker.current ? config.check : config.text
                        font.family: config.font
                        font.pointSize: 11
                    }
                    MouseArea {
                        id: itemArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            picker.visible = false;
                            picker.picked(index);
                        }
                    }
                }
            }
        }
    }

    // The models have no index accessors in QML; read the names through delegates
    Repeater {
        model: sessionModel
        Item {
            Component.onCompleted: {
                var names = root.sessionNames.slice();
                names[index] = model.name;
                root.sessionNames = names;
            }
        }
    }

    Repeater {
        model: userModel
        Item {
            Component.onCompleted: {
                var names = root.userNames.slice();
                names[index] = model.name;
                root.userNames = names;
                // Fall back to the first user when SDDM remembers none
                if (root.user === "" && index === 0)
                    root.user = model.name;
            }
        }
    }

    // The user Repeater has run by now; start in the name field when there is no list
    Component.onCompleted: Qt.callLater(function () {
        if (root.manualUser)
            username.forceActiveFocus();
    })

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false;
            root.failed = true;
            password.text = "";
            password.forceActiveFocus();
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            var now = new Date();
            clock.text = Qt.formatTime(now, "HH:mm");
            date.text = Qt.formatDate(now, "dddd, MMMM dd");
        }
    }

    Text {
        id: clock
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -300
        color: config.text
        font.family: config.font
        font.weight: Font.Light
        font.pointSize: 65
    }

    Text {
        id: date
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -240
        color: config.text
        font.family: config.font
        font.weight: Font.Light
        font.pointSize: 17
    }

    Rectangle {
        id: userField
        visible: root.manualUser
        width: 250
        height: 50
        radius: height / 2
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: field.top
        anchors.bottomMargin: 12
        color: config.entryBackground
        border.width: 2
        border.color: root.failed ? config.fail : config.entryBorder
        opacity: username.text === "" && !username.activeFocus ? 0.6 : 1.0

        Behavior on opacity { NumberAnimation { duration: 150 } }

        TextInput {
            id: username
            anchors.fill: parent
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            verticalAlignment: TextInput.AlignVCenter
            horizontalAlignment: TextInput.AlignHCenter
            text: userModel.lastUser
            color: config.text
            font.family: config.font
            font.pointSize: 14
            clip: true
            enabled: !root.busy
            KeyNavigation.tab: password

            onTextEdited: root.failed = false
            Keys.onReturnPressed: password.forceActiveFocus()
            Keys.onEnterPressed: password.forceActiveFocus()

            Text {
                anchors.centerIn: parent
                visible: username.text === ""
                text: "Username"
                color: config.text
                opacity: 0.5
                font: username.font
            }
        }
    }

    Rectangle {
        id: field
        width: 250
        height: 50
        radius: height / 2
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -20
        color: config.entryBackground
        border.width: 2
        border.color: root.failed ? config.fail
                    : root.busy ? config.check
                    : keyboard.capsLock ? config.capslock
                    : config.entryBorder
        opacity: password.text === "" ? 0.6 : 1.0

        Behavior on opacity { NumberAnimation { duration: 150 } }

        TextInput {
            id: password
            anchors.fill: parent
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            verticalAlignment: TextInput.AlignVCenter
            horizontalAlignment: TextInput.AlignHCenter
            echoMode: TextInput.Password
            passwordCharacter: "•"
            color: config.text
            font.family: config.font
            font.pointSize: 14
            clip: true
            focus: true
            enabled: !root.busy
            KeyNavigation.backtab: username

            onTextEdited: root.failed = false
            // With a list open, Up/Down/Enter/Esc work the list; otherwise
            // Up/Down switch user, Enter logs in and Esc clears the password.
            // F1 power menu, F2 sessions, F3 users.
            Keys.onReturnPressed: root.openPicker() ? root.openPicker().pick() : root.login()
            Keys.onEnterPressed: root.openPicker() ? root.openPicker().pick() : root.login()
            Keys.onEscapePressed: {
                if (root.openPicker())
                    root.closePickers();
                else
                    text = "";
            }
            Keys.onUpPressed: root.openPicker() ? root.openPicker().move(-1) : root.cycleUser(-1)
            Keys.onDownPressed: root.openPicker() ? root.openPicker().move(1) : root.cycleUser(1)
            Keys.onPressed: function (event) {
                if (event.key === Qt.Key_F1 && powerButton.visible) {
                    root.togglePicker(powerPicker);
                    event.accepted = true;
                } else if (event.key === Qt.Key_F2) {
                    root.togglePicker(sessionPicker);
                    event.accepted = true;
                } else if (event.key === Qt.Key_F3 && root.userNames.length > 1) {
                    root.togglePicker(userPicker);
                    event.accepted = true;
                }
            }
        }
    }

    // User menu, above the password field
    Rectangle {
        id: userPill
        visible: !root.manualUser
        readonly property bool selectable: root.userNames.length > 1
        width: userField.width
        height: userField.height
        radius: height / 2
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: field.top
        anchors.bottomMargin: 12
        color: userArea.containsMouse || userPicker.visible
               ? Qt.lighter(config.entryBackground, 1.25) : config.entryBackground
        border.width: 2
        border.color: config.entryBorder
        opacity: selectable ? 1.0 : 0.6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 36
            anchors.rightMargin: 36
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: root.user
            color: config.text
            font.family: config.font
            font.pointSize: 14
        }

        Canvas {
            id: chevron
            visible: userPill.selectable
            width: 12
            height: 8
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            property color stroke: config.text
            onStrokeChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                ctx.lineWidth = 2;
                ctx.lineCap = "round";
                ctx.lineJoin = "round";
                ctx.strokeStyle = stroke;
                ctx.beginPath();
                ctx.moveTo(1, 1);
                ctx.lineTo(width / 2, height - 1);
                ctx.lineTo(width - 1, 1);
                ctx.stroke();
            }
        }

        MouseArea {
            id: userArea
            anchors.fill: parent
            enabled: userPill.selectable
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.togglePicker(userPicker)
        }
    }

    // Power menu, bottom left
    IconButton {
        id: powerButton
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 30
        visible: root.powerLabels.length > 0
        active: powerPicker.visible
        onClicked: root.togglePicker(powerPicker)

        Canvas {
            anchors.fill: parent
            property color stroke: config.text
            onStrokeChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                var cx = width / 2, cy = height / 2 + 1, r = width * 0.38;
                ctx.lineWidth = 2;
                ctx.lineCap = "round";
                ctx.strokeStyle = stroke;
                // Ring open at the top, then the bar through the gap
                ctx.beginPath();
                ctx.arc(cx, cy, r, -Math.PI / 3, 4 * Math.PI / 3, false);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(cx, 2);
                ctx.lineTo(cx, cy - 1);
                ctx.stroke();
            }
        }
    }

    // Session menu, bottom right
    IconButton {
        id: cogButton
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 30
        active: sessionPicker.visible
        onClicked: root.togglePicker(sessionPicker)

        Canvas {
            id: cog
            anchors.fill: parent
            property color fill: config.text
            onFillChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                var cx = width / 2, cy = height / 2, teeth = 8;
                var rOuter = width / 2, rInner = width * 0.36, rHole = width * 0.15;
                ctx.beginPath();
                for (var i = 0; i < teeth * 2; i++) {
                    var r = i % 2 === 0 ? rOuter : rInner;
                    var a0 = i / (teeth * 2) * 2 * Math.PI;
                    var a1 = (i + 1) / (teeth * 2) * 2 * Math.PI;
                    ctx.lineTo(cx + r * Math.cos(a0), cy + r * Math.sin(a0));
                    ctx.lineTo(cx + r * Math.cos(a1), cy + r * Math.sin(a1));
                }
                ctx.closePath();
                ctx.moveTo(cx + rHole, cy);
                ctx.arc(cx, cy, rHole, 0, 2 * Math.PI, false);
                ctx.closePath();
                ctx.fillRule = Qt.OddEvenFill;
                ctx.fillStyle = fill;
                ctx.fill();
            }
        }
    }

    // Key hints beside the buttons, for use without a mouse
    component KeyHint: Text {
        color: config.text
        opacity: 0.5
        font.family: config.font
        font.pointSize: 10
    }

    KeyHint {
        visible: powerButton.visible
        anchors.left: powerButton.right
        anchors.leftMargin: 10
        anchors.verticalCenter: powerButton.verticalCenter
        text: "F1"
    }

    // Session name, beside the cog
    Text {
        id: sessionLabel
        anchors.right: cogButton.left
        anchors.rightMargin: 12
        anchors.verticalCenter: cogButton.verticalCenter
        text: root.sessionNames[root.sessionIndex] || ""
        color: config.text
        opacity: sessionArea.containsMouse ? 0.75 : 1.0
        font.family: config.font
        font.pointSize: 12
        MouseArea {
            id: sessionArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.togglePicker(sessionPicker)
        }
    }

    KeyHint {
        anchors.right: sessionLabel.left
        anchors.rightMargin: 10
        anchors.verticalCenter: cogButton.verticalCenter
        text: "F2"
    }

    KeyHint {
        visible: userPill.visible && userPill.selectable
        anchors.left: userPill.right
        anchors.leftMargin: 10
        anchors.verticalCenter: userPill.verticalCenter
        text: "F3"
    }

    // Clicking anywhere outside an open list closes it
    MouseArea {
        anchors.fill: parent
        enabled: sessionPicker.visible || userPicker.visible || powerPicker.visible
        onClicked: root.closePickers()
    }

    PickerList {
        id: sessionPicker
        anchors.right: cogButton.right
        anchors.bottom: cogButton.top
        anchors.bottomMargin: 10
        items: root.sessionNames
        current: root.sessionIndex
        onPicked: function (index) {
            root.sessionIndex = index;
            password.forceActiveFocus();
        }
    }

    PickerList {
        id: userPicker
        anchors.horizontalCenter: userPill.horizontalCenter
        anchors.bottom: userPill.top
        anchors.bottomMargin: 10
        width: userPill.width
        items: root.userNames
        current: root.userNames.indexOf(root.user)
        onPicked: function (index) {
            root.selectUser(index);
        }
    }

    PickerList {
        id: powerPicker
        anchors.left: powerButton.left
        anchors.bottom: powerButton.top
        anchors.bottomMargin: 10
        width: 180
        items: root.powerLabels
        onPicked: function (index) {
            root.runPowerAction(root.powerLabels[index]);
        }
    }
}
