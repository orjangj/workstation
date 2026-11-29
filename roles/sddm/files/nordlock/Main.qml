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
    property bool busy: false
    property bool failed: false

    function login() {
        if (busy || password.text === "")
            return;
        busy = true;
        failed = false;
        sddm.login(user, password.text, sessionIndex);
    }

    function nextSession() {
        if (sessionNames.length > 0)
            sessionIndex = (sessionIndex + 1) % sessionNames.length;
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

    // Fall back to the first user when SDDM remembers none
    Repeater {
        model: userModel
        Item {
            Component.onCompleted: {
                if (root.user === "" && index === 0)
                    root.user = model.name;
            }
        }
    }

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

            onTextEdited: root.failed = false
            Keys.onReturnPressed: root.login()
            Keys.onEnterPressed: root.login()
            Keys.onEscapePressed: text = ""
            Keys.onPressed: function (event) {
                if (event.key === Qt.Key_F2) {
                    root.nextSession();
                    event.accepted = true;
                }
            }
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 50
        text: root.user
        color: config.text
        font.family: config.font
        font.weight: Font.Light
        font.pointSize: 20
    }

    // Power actions, bottom left
    Row {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 30
        spacing: 24

        Text {
            visible: sddm.canReboot
            text: "Reboot"
            color: config.text
            opacity: rebootArea.containsMouse ? 1.0 : 0.6
            font.family: config.font
            font.pointSize: 12
            MouseArea {
                id: rebootArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: sddm.reboot()
            }
        }

        Text {
            visible: sddm.canPowerOff
            text: "Power off"
            color: config.text
            opacity: powerArea.containsMouse ? 1.0 : 0.6
            font.family: config.font
            font.pointSize: 12
            MouseArea {
                id: powerArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: sddm.powerOff()
            }
        }
    }

    // Session, bottom right: click or F2 to switch
    Text {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 30
        text: (root.sessionNames[root.sessionIndex] || "") + "  ·  F2"
        color: config.text
        opacity: sessionArea.containsMouse ? 1.0 : 0.6
        font.family: config.font
        font.pointSize: 12
        MouseArea {
            id: sessionArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.nextSession()
        }
    }
}
