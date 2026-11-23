import QtQuick

// Wiersz miksera: ikona (klik wycisza, jak w pigułce wyjścia), nazwa, procent
// i suwak. Sam nie wie, czy steruje wyjściem, czy aplikacją — zgłasza tylko
// volumeMoved / muteToggled.
//
// Bez hoverEnabled: element z hoverem zabiera go podkładce wyspy (patrz
// DynamicIsland, hover z trzech źródeł). Liczy się tylko `dragging`, bo suwak
// ciągnięty do końca wyjeżdża kursorem poza wyspę i bez tego zwinęłaby się
// w trakcie przeciągania.
Item {
    id: row

    property string label: ""
    // Obraz (ikona aplikacji), a gdy pusty — ikonka IslandIcon (wyjście)
    // albo, bez obu, pierwsza litera nazwy.
    property string iconSource: ""
    property string iconKind: ""
    property real volume: 0
    property bool muted: false
    property color accent: "#ededf0"

    signal volumeMoved(real value)
    signal muteToggled()

    readonly property bool dragging: grab.pressed

    // Odpowiedź PipeWire przychodzi po chwili: przy przeciąganiu pokazujemy
    // wartość spod kursora, inaczej gałka drgałaby między nią a poprzednim
    // odczytem. Strumień bywa głośniejszy niż 100% (ustawiony w pavucontrol) —
    // procent mówi wtedy prawdę, a suwak stoi na końcu.
    readonly property real level: grab.pressed ? grab.dragValue : volume
    readonly property real sliderLevel: Math.max(0, Math.min(1, level))

    implicitHeight: 44

    // ---- ikona = wyciszenie ----
    Item {
        id: iconBox

        width: 30
        height: 30
        anchors.verticalCenter: parent.verticalCenter
        scale: iconMouse.pressed ? 0.88 : 1

        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }

        Rectangle {
            anchors.fill: parent
            radius: 9
            antialiasing: true
            color: Qt.rgba(1, 1, 1, 0.08)
            visible: !appImage.shown
        }

        Image {
            id: appImage

            readonly property bool shown: status === Image.Ready

            anchors.centerIn: parent
            width: 28
            height: 28
            // Synchronicznie: dostawca image://icon nie jest wątkowo bezpieczny
            // (patrz NotificationService).
            source: row.iconSource
            sourceSize: Qt.size(56, 56)
            smooth: true
            opacity: row.muted ? 0.35 : 1

            Behavior on opacity { NumberAnimation { duration: 140 } }
        }

        Text {
            anchors.centerIn: parent
            visible: !appImage.shown && row.iconKind === ""
            text: row.label.charAt(0).toUpperCase()
            color: row.muted ? "#78787f" : "#e2e2e6"
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }

        IslandIcon {
            anchors.centerIn: parent
            visible: !appImage.shown && row.iconKind !== ""
            kind: row.muted ? "volumeOff" : row.iconKind
            size: 15
            color: row.muted ? "#e5484d" : "#e2e2e6"
        }

        // Wyciszona aplikacja: jej ikona zostaje, plakietka mówi resztę.
        Rectangle {
            x: parent.width - 14
            y: parent.height - 14
            width: 16
            height: 16
            radius: 8
            antialiasing: true
            color: "#0a0a0c"
            visible: row.muted && row.iconKind === ""

            IslandIcon {
                anchors.centerIn: parent
                kind: "volumeOff"
                size: 11
                color: "#e5484d"
            }
        }

        MouseArea {
            id: iconMouse
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: row.muteToggled()
        }
    }

    // ---- nazwa i procent ----
    Text {
        anchors.left: iconBox.right
        anchors.leftMargin: 12
        anchors.right: percent.left
        anchors.rightMargin: 8
        y: 5
        elide: Text.ElideRight
        text: row.label
        color: row.muted ? "#78787f" : "#e2e2e6"
        font.pixelSize: 12
        font.weight: Font.DemiBold

        Behavior on color { ColorAnimation { duration: 140 } }
    }

    Text {
        id: percent
        anchors.right: parent.right
        y: 6
        text: Math.round(row.level * 100) + "%"
        color: row.muted ? "#78787f" : "#9a9aa2"
        font.pixelSize: 11

        Behavior on color { ColorAnimation { duration: 140 } }
    }

    // ---- suwak ----
    // Obszar chwytu wyższy niż tor: w 4 px nikt nie trafi. Gałka nie może
    // wyjść poza obszar na skrajnych wartościach, stąd knobPad.
    MouseArea {
        id: grab

        readonly property real knobPad: 7
        readonly property real travel: width - 2 * knobPad
        readonly property real knobX: knobPad + row.sliderLevel * travel
        property real dragValue: 0

        anchors.left: iconBox.right
        anchors.leftMargin: 12 - knobPad
        anchors.right: parent.right
        y: 20
        height: parent.height - y
        preventStealing: true
        cursorShape: Qt.SizeHorCursor

        // Zaokrąglenie do pełnego procentu, jak w AudioService.stepVolume.
        function set(x) {
            const v = (x - knobPad) / travel;
            dragValue = Math.round(Math.max(0, Math.min(1, v)) * 100) / 100;
            row.volumeMoved(dragValue);
        }

        onPressed: mouse => set(mouse.x)
        onPositionChanged: mouse => { if (pressed) set(mouse.x); }

        Rectangle {
            x: grab.knobPad
            y: 9
            width: grab.travel
            height: 4
            radius: 2
            antialiasing: true
            color: Qt.rgba(1, 1, 1, 0.12)

            Rectangle {
                width: grab.knobX - grab.knobPad
                height: parent.height
                radius: parent.radius
                antialiasing: true
                // Wyciszone: poziom zostaje jako duch, jak w pigułce wyjścia.
                color: row.muted ? Qt.rgba(1, 1, 1, 0.2) : row.accent

                Behavior on color { ColorAnimation { duration: 160 } }
            }
        }

        Rectangle {
            x: Math.round(grab.knobX - width / 2)
            y: 5
            width: 12
            height: 12
            radius: 6
            antialiasing: true
            color: row.muted ? "#78787f" : "#f2f2f2"
            scale: grab.pressed ? 1.2 : 1

            Behavior on color { ColorAnimation { duration: 160 } }
            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
        }

        // Kółko nad suwakiem: krok głośności na ZĄBEK, sumowane jak w pigułce
        // wyjścia (touchpad przysyła drobne porcje). Poza suwakiem zdarzenie
        // leci do listy i ją przewija.
        WheelHandler {
            target: null
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            property real accum: 0

            onWheel: event => {
                const dy = event.angleDelta.y;
                if (dy === 0) return;
                if ((accum > 0) !== (dy > 0)) accum = 0;
                accum += dy;

                let v = row.volume;
                let moved = false;
                while (Math.abs(accum) >= AudioService.volumeWheelDelta) {
                    v += accum > 0 ? AudioService.volumeStep : -AudioService.volumeStep;
                    accum += accum > 0 ? -AudioService.volumeWheelDelta : AudioService.volumeWheelDelta;
                    moved = true;
                }
                if (moved) row.volumeMoved(Math.round(Math.max(0, Math.min(1, v)) * 100) / 100);
            }
        }
    }
}
