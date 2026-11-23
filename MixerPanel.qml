import QtQuick
import Quickshell

// Mikser na całą wyspę: głośność wyjścia i pod nią po wierszu na aplikację.
// Otwiera go środkowy przycisk na pigułce wyjścia; strumienie i ich łączenie
// w aplikacje są w AudioService.
//
// Wysokość idzie za liczbą aplikacji, do maxRows wierszy (dłuższa lista się
// przewija). Najniższy wariant nie schodzi poniżej karty muzyki, więc kursor,
// który kliknął w pigułkę, zostaje w masce okna.
Item {
    id: panel

    property color accent: "#38d47a"
    signal closed()

    readonly property bool hovering: btnBack.hovering || masterRow.dragging || heldRows > 0
    // Licznik, nie OR po delegatach — delegaty powstają i giną razem ze
    // strumieniami, także pod kursorem.
    property int heldRows: 0

    property int rowHeight: 44
    property int maxRows: 5
    // Nagłówek, wiersz wyjścia, kreska i marginesy.
    readonly property int chromeHeight: 123
    readonly property int maxHeight: chromeHeight + maxRows * rowHeight
    readonly property int appCount: AudioService.apps.length

    implicitWidth: 440
    implicitHeight: chromeHeight + Math.min(maxRows, Math.max(1, appCount)) * rowHeight

    // 1 aplikacja, 2–4 aplikacje, 5–21 aplikacji, 22 aplikacje…
    function appsLabel(n) {
        if (n === 0) return "Żadna aplikacja nie gra";
        const tens = n % 100, ones = n % 10;
        if (n === 1) return "1 aplikacja";
        if (ones >= 2 && ones <= 4 && (tens < 12 || tens > 14)) return n + " aplikacje";
        return n + " aplikacji";
    }

    // Tło: drugi klik środkowym zamyka, jak drugi klik w nakładkę Wi-Fi.
    // Lewy połykany, bo pudło obok suwaka przypięłoby wyspę (jej MouseArea
    // leży niżej) i zostałaby otwarta po zamknięciu miksera.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: mouse => { if (mouse.button === Qt.MiddleButton) panel.closed(); }
    }

    // ---- nagłówek ----
    Item {
        id: header

        x: 16
        y: 14
        width: parent.width - 32
        height: 30

        IslandButton {
            id: btnBack
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            kind: "back"
            onClicked: panel.closed()
        }

        Column {
            anchors.left: btnBack.right
            anchors.leftMargin: 11
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: "Mikser"
                color: "#f5f5f5"
                font.pixelSize: 15
                font.weight: Font.DemiBold
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: panel.appsLabel(panel.appCount)
                color: "#9a9aa2"
                font.pixelSize: 11
            }
        }
    }

    // ---- wyjście ----
    MixerRow {
        id: masterRow

        x: 16
        y: header.y + header.height + 8
        width: parent.width - 32
        height: panel.rowHeight

        label: AudioService.currentLabel
        iconKind: AudioService.currentIcon
        volume: AudioService.volume
        muted: AudioService.muted
        accent: "#ededf0"
        enabled: AudioService.volumeReady

        onVolumeMoved: value => {
            // Podgłośnienie wyciszonego ma je odciszyć, jak przy kółku.
            if (AudioService.muted && value > 0) AudioService.toggleMute();
            AudioService.setVolume(value);
        }
        onMuteToggled: AudioService.toggleMute()
    }

    Rectangle {
        id: divider
        x: 16
        y: masterRow.y + masterRow.height + 4
        width: parent.width - 32
        height: 1
        color: Qt.rgba(1, 1, 1, 0.08)
    }

    // ---- aplikacje ----
    Text {
        x: 16
        y: list.y
        width: list.width
        height: panel.rowHeight
        visible: panel.appCount === 0
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        text: "Włącz coś, a pojawi się tutaj"
        color: "#78787f"
        font.pixelSize: 12
    }

    ListView {
        id: list

        x: 16
        y: divider.y + divider.height + 4
        width: parent.width - 32
        height: Math.min(panel.maxRows, panel.appCount) * panel.rowHeight
        clip: true
        // interactive: false wyłączyłoby też kółko, a przeciągać i tak się
        // tu nie da — suwaki mają preventStealing.
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds

        // ScriptModel porównuje stare i nowe wartości, więc wiersz żyje tak
        // długo, jak aplikacja. Goła tablica przebudowałaby wszystkie delegaty
        // przy każdej zmianie, a `apps` przelicza się nawet przy zmianie
        // tytułu karty w przeglądarce — przeciągany suwak wypadałby spod kursora.
        //
        // Schowany panel nie buduje wierszy: ListView tworzy delegaty także
        // niewidoczny, a ikony ładują się synchronicznie — kosztowałoby to
        // przy każdym najechaniu na wyspę, w trakcie animacji rozwijania.
        model: ScriptModel { values: panel.visible ? AudioService.apps.map(a => a.key) : [] }

        add: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic }
        }
        displaced: Transition {
            NumberAnimation { property: "y"; duration: 200; easing.type: Easing.OutCubic }
        }

        delegate: MixerRow {
            id: appRow

            required property string modelData
            readonly property var app: AudioService.apps.find(a => a.key === modelData) ?? null

            width: list.width
            height: panel.rowHeight

            label: app ? app.name : ""
            iconSource: app ? app.icon : ""
            volume: app ? AudioService.appVolume(app) : 0
            muted: app ? AudioService.appMuted(app) : false
            accent: panel.accent

            onVolumeMoved: value => { if (app) AudioService.setAppVolume(app, value); }
            onMuteToggled: if (app) AudioService.toggleAppMute(app)

            property bool held: false
            onDraggingChanged: {
                if (dragging === held) return;
                held = dragging;
                panel.heldRows += dragging ? 1 : -1;
            }
            // Aplikacja zamknięta w trakcie przeciągania zostawiłaby licznik
            // zawyżony, a wyspa nigdy by się nie zwinęła.
            Component.onDestruction: if (held) panel.heldRows -= 1
        }
    }

    // Wygaszenie krawędzi listy: ucięty wiersz wygląda wtedy na "jest
    // więcej", a nie na błąd układu. Kolor tła wyspy.
    Rectangle {
        x: list.x
        y: list.y
        width: list.width
        height: 24
        visible: !list.atYBeginning
        gradient: Gradient {
            GradientStop { position: 0; color: "#0a0a0c" }
            GradientStop { position: 1; color: Qt.rgba(0.04, 0.04, 0.05, 0) }
        }
    }

    Rectangle {
        x: list.x
        y: list.y + list.height - height
        width: list.width
        height: 24
        visible: !list.atYEnd
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0.04, 0.04, 0.05, 0) }
            GradientStop { position: 1; color: "#0a0a0c" }
        }
    }
}
