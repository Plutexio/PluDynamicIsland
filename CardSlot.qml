import QtQuick

// Slot karuzeli kart. Karty leżą jedna pod drugą jak lista: slot ma wysokość
// swojej karty, a pozycję (slotY) liczy właściciel z sumy wysokości kart nad
// nim. Zawartość wyśrodkowuje właściciel. Do tego głębia przy przewijaniu
// kółkiem — karta odjeżdżająca od środka maleje i przygasa, wjeżdżająca rośnie.
//
// Odległość liczy się z `stripOffset` paska (środek aktywnej karty w jego
// układzie), czyli z tej samej animowanej wartości, która przesuwa karty.
// W spoczynku aktywna karta ma odległość 0, a reszta ≥ 1 i i tak leży poza
// wyspą — efekt nic nie kosztuje, póki nikt nie przewija. Kartę ustawioną
// przez wyspę (powiadomienie) pasek stawia bez animacji, więc i tu nic się
// nie dzieje.
Item {
    id: slot

    property int card: -1
    property real slotY: 0
    property real slotHeight: 0
    // Droga "jednej karty" dla głębi: wysokość slotu plus odstęp do sąsiada.
    // Sloty mają różne wysokości, więc stała z indeksu tu nie wystarcza.
    property real pitch: 1
    property real stripOffset: 0
    property bool depth: true
    // Ta karta jest teraz na wyspie (rozwiniętej, bez nakładki) — od tego
    // startuje wejście kaskadowe treści.
    property bool current: false

    // Skala i przygaszenie przy odległości jednego slotu. Skala zostawia
    // kartę czytelną; mocniej zmniejszona wyglądała, jakby odpadała.
    property real minScale: 0.9
    property real minOpacity: 0.35

    readonly property real distance:
        Math.min(1, Math.abs(y + height / 2 - stripOffset) / Math.max(1, pitch))

    y: slotY
    width: parent ? parent.width : 0
    height: slotHeight
    visible: card >= 0

    scale: depth ? 1 - (1 - minScale) * distance : 1
    opacity: depth ? 1 - (1 - minOpacity) * distance : 1
}
