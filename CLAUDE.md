# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Czym to jest

Dynamiczna wyspa w stylu iOS dla **Quickshell** (Wayland, layer-shell). Czysty QML —
brak kroku budowania, brak testów, brak zależności poza tymi z systemu.

Cel: pływająca pigułka na górze ekranu, która w spoczynku pokazuje zegar, okładkę
i spektrum dźwięku, a po najechaniu rozwija się w karuzelę kart (AirPodsy | muzyka |
Discord | zegar | łączność | powiadomienia) przewijaną kółkiem. Karta łączności
otwiera nakładki Wi-Fi i Bluetootha, które zastępują karuzelę i rozciągają wyspę
do 620 × 360 px. Podczas rozmowy na Discordzie obok zwiniętej pigułki
stoi druga, mała, z nazwą kanału i timerem.

Środowisko docelowe: Quickshell 0.3.1, Qt 6.11, Wayland. Działa na **Hyprlandzie**
(tu: 0.56.2) i na KDE/KWin — różnice są wypunktowane niżej, w "Dwa kompozytory".

## Polecenia

```sh
qs -p .                                        # uruchomienie z katalogu projektu
qs -p . --no-color --log-times > IslandLogs.log 2>&1   # z logiem do pliku
timeout 8 qs -p . --no-color > IslandLogs.log 2>&1     # przebieg kontrolny
grep -acE "WARN|ERROR|error:" IslandLogs.log   # 2 = czysto (patrz niżej)
hyprctl monitors                               # nazwy monitorów (Hyprland)
kscreen-doctor -o                              # nazwy monitorów (KDE)
hyprctl globalshortcuts                        # czy skrót wyspy się zarejestrował
```

Kod wyjścia `124` z `timeout` oznacza sukces — proces dożył do końca limitu.

Dwa `WARN quickshell.desktopentry: … invalid line … "\t"` w każdym przebiegu to
nie regresja: samotny tabulator mają `valve-steamvr.desktop` i `valve-vrmonitor.desktop`
ze Steama, a wyspa skanuje wpisy `.desktop` od startu (`NotificationService.appCount`).

### Weryfikacja zmian

**`qmllint` jest tu bezużyteczny.** Nie rozwiązuje typów Quickshella i cicho
przepuszcza nawet zmyśloną właściwość na `PanelWindow`. Jedyna realna walidacja to
uruchomienie i sprawdzenie logu — QML zgłasza błędy powiązań, pętle i problemy
układu dopiero w czasie działania.

Wzorzec sondowania: tymczasowy plik `_probe_*.qml` w katalogu projektu, który
instancjonuje badany komponent i wypisuje wartości przez `console.log`, uruchamiany
przez `timeout N qs -p ./_probe_x.qml`, kasowany po pomiarze. Id-ki QML są widoczne
tylko w obrębie swojego pliku — żeby zmierzyć coś w środku komponentu, trzeba
wstrzyknąć log do niego samego, nie do sondy.

**Działająca instancja użytkownika przeładowuje pliki z tego katalogu na żywo.**
Sonda wstrzyknięta do pliku projektu wykona się także w jego instancji — a jeśli
sonda przełącza Bluetooth, skanuje albo klika, zrobi to naprawdę, na jego pulpicie,
i pomyli pomiar (dwie instancje widzą nawzajem swoje skutki). Sondy, które zmieniają
stan systemu, uruchamiaj z **kopii** projektu w katalogu roboczym sesji, nie z tego
katalogu. Sondy czysto odczytowe mogą zostać w projekcie, ale i tak kasuj je od razu.

Nowy komponent zapisuj **przed** plikiem, który go używa. W odwrotnej kolejności
przeładowanie pada („MixerPanel is not a type”), a sam nowy plik następnego nie
wywołuje (zmierzone) — instancja zostaje na starej wersji, bez widocznego objawu.
Po wdrożeniu sprawdź `qs log -p . --no-color | tail`.

**Wyglądu nie oceniaj na ślepo.** `grim`, `slurp` ani `wayshot` nie są tu
zainstalowane, ale Qt potrafi zrobić zrzut samo: `item.grabToImage(r =>
r.saveToFile("/tmp/x.png"), Qt.size(w, h))` w sondzie zapisuje PNG, który da się
obejrzeć. To jedyny sposób, żeby zobaczyć układ, zanim zobaczy go użytkownik.
Uwaga: zrzut zrobiony w tym samym tiku co zmiana stanu łapie animacje `Behavior`
**przed** startem (podświetlenie wygląda wtedy na nieistniejące) — daj timerowi
kilkaset ms.
`grabToImage` na `contentItem` okna (`PanelWindow`) nie działa („item has no
QML engine") — żeby złapać wyspę razem z rodzeństwem (pigułki, ramka, fala),
owiń w KOPII całą scenę w zwykły `Item` i łap jego. Zrzuty z działającego okna
przychodzą ze zmiennym opóźnieniem (dwa zrzuty 150 ms od siebie potrafiły
pokazać tę samą klatkę), więc stanów pośrednich animacji nie łap zegarem:
spowolnij animację w sondzie (`duration: 8000`) i dopiero wtedy rób klatki.

Czego **nie da się** tu sprawdzić: ruchu kursora. Brak `ydotool`/`dotool`, użytkownik
nie jest w grupie `input`, a Wayland z założenia nie pozwala klientom przesuwać
wskaźnika. Hover, najechanie i klikanie musi potwierdzić użytkownik — geometrię
policz i zmierz, ale nie twierdź, że interakcja działa.

Trasę kliknięć da się za to sprawdzić bez kompozytora: `import QtTest` w KOPII,
`TestCase { id: tc; when: false }` i `tc.mouseClick(item, x, y, Qt.MiddleButton)`
(także `mousePress`/`mouseMove`/`mouseWheel`) wstrzykują zdarzenia wprost do okna.
Sztuczny ruch przestawia hover i wyspa się zwija, więc na czas testu w kopii
`expanded` dostaje `|| true`.
`WlrLayershell.layer: WlrLayer.Background` w kopii chowa okno testowe pod oknami.
To dowód na trasę zdarzeń, nie na hover pod prawdziwym kursorem.

Uwaga przy liczeniu procesów: `pgrep -f 'cava -p'` łapie też własną linię poleceń
powłoki. Używaj `pgrep -xc cava`. Przy sprawdzaniu sierot pamiętaj, że użytkownik
zwykle ma **własną** działającą instancję wyspy — sprawdź rodzica przez
`ps -o ppid=`, zanim uznasz proces za wyciek. To samo dotyczy `discord_bridge.py`.

Każde uruchomienie wyspy (także `timeout 8 qs`) bez zapisanego tokena wysyła do
Discorda nowe `AUTHORIZE`, a ten pokazuje użytkownikowi kolejne okno zgody. Przy
serii przebiegów kontrolnych to normalne, ale warto uprzedzić.

## Architektura

`shell.qml` (`ShellRoot`) → `Variants` po przefiltrowanych ekranach →
jedna instancja `DynamicIsland` (`PanelWindow`). Singletony w katalogu konfiguracji
Quickshell rejestrują się same — **nie dodawaj `qmldir`**, zepsuje to niejawny
import pozostałych komponentów.

### Dwa kompozytory

Wyspa chodzi na Hyprlandzie i na KWinie. Miejsca, w których to widać:

- **Monitor.** `general.screen` w `config.jsonc` (→ `islandScreen` w `shell.qml`);
  puste = automat (ekran w punkcie `(0,0)`, potem pierwszy z listy). Nie wpisuj
  nazwy na stałe w `config.default.jsonc` — to psuje projekt na drugiej maszynie.
- **Skrót globalny.** `hyprland-global-shortcuts-v1` ma tylko Hyprland, więc
  `GlobalShortcut` siedzi w osobnym pliku (`HyprlandShortcut.qml`) ładowanym
  `Loaderem` po `Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")`. Import
  `Quickshell.Hyprland` w pliku ładowanym zawsze dawałby ostrzeżenie na KDE.
  Na KDE zostaje IPC (`qs -p . ipc call island toggle`).
- **Podnoszenie okien.** Hyprland wystawia `wlr-foreign-toplevel-management`
  i `ToplevelManager` widzi tam okna z `appId` (zmierzone: `kitty`, `zen`) —
  robi to więc QML (`NotificationService.raiseToplevel`). KWin tego protokołu
  nie ma i lista jest pusta, więc tam wchodzi `window_activator.py`. Dopasowanie
  w OBU ścieżkach idzie tylko po `appId`/klasie, nigdy po tytule.
- **Agent BlueZ.** Na KDE trzyma go bluedevil, na Hyprlandzie **nie ma go
  wcale** — bez własnego agenta `pair()` pada od razu. Patrz BluetoothService.
- **Demon powiadomień.** Brama na `NameHasOwner` działa tak samo; na Hyprlandzie
  nazwa `org.freedesktop.Notifications` jest zwykle wolna od startu.

### Trzy niezależne geometrie

To jest najważniejszy pomysł w tym kodzie i źródło większości dotychczasowych błędów.
Wyspa ma **trzy** rozmiary, które celowo nie są tym samym:

1. **Wizualny** — `island.width/height`, animowany sprężyście (~520 ms `OutBack`).
2. **Zasięg** — `reachWidth/reachHeight` = `max(animowany, docelowy)`. Skacze do
   rozmiaru docelowego natychmiast. Używany przez maskę wejściową okna
   (`mask: Region`) i przez podkładkę hovera.
3. **Zawartość** — treść rozwinięta ma stały rozmiar i jest wyśrodkowana, a wyspa
   ją przycina. Dzięki temu układ nie przelicza się w trakcie animacji.

Rozmiar docelowy zależy od aktywnej karty (`cardWidths[currentCard]`). Karuzela
jest **pionowa**: karty leżą w pasku `cardStrip` jedna pod drugą jak lista, każda
w slocie o **swojej** wysokości (`cardOffsets` = suma wysokości kart wyżej plus
`cardGap`), z zawartością wyśrodkowaną w slocie. `stripOffset` to środek aktywnej
karty w układzie paska, a pasek ma `y` liczony z **animowanej** wysokości wyspy,
więc aktywna karta zostaje w środku przez cały czas rozciągania, a sąsiednie są
poza wyspą. `cardGap` (24) musi przekraczać przestrzelenie sprężyny (~3%
wysokości), inaczej brzeg sąsiada mignąłby na krawędzi. Karta NAD aktywną, która
zmienia wysokość (minutniki), przesuwa slot aktywnej, a `stripOffset` jedzie z nim
— aktywna nie drgnie (zmierzone: +60 px na zegarze, środek łączności bez zmian,
także tuż po przejeździe kółkiem). Dlatego `animateCardChange` gaśnie na końcu
przejazdu: pozostawiona animowałaby też zmiany wysokości i karta podskakiwała
o 40 px (zmierzone przed poprawką).
Przewijanie to animacja `stripOffset`, nie `y` — `y` musi pozostać powiązaniem. Animuje się **tylko zmiana karty kółkiem**: kartę
ustawioną przez wyspę (powiadomienie, transfer, zmiana utworu, pigułka rozmowy)
widać od razu na miejscu, inaczej przejazd kart nakłada się na rozwijanie.
Każda zmiana idzie przez `setCard(karta, animowane)`, które ustawia
`animateCardChange` przed przypisaniem.

Aktywna karta jest pamiętana po **nazwie** (`currentKey`), a `currentCard` to
indeks wyprowadzony z `cardKeys` — karta AirPodsów wchodzi do karuzeli (nad
muzyką, indeks 0) tylko przy połączonych słuchawkach i przesuwa indeksy
wszystkich kart. `cardDiscord` itd. to `cardKeys.indexOf(...)`, nie stałe. Nowa karta =
wpis w `cardKeys` + `cardSizes`. `airPodsShown` przestawia `Connections`, nie
powiązanie: `animateCardChange` musi zgasnąć **przed** zmianą układu, inaczej
pasek przejechałby o slot przy połączeniu słuchawek.

Zasięg **musi** wyprzedzać animację. Kursor jest szybszy niż 520 ms sprężyny: gdyby
maska szła za animacją, kursor sięgający po skrajny prawy przycisk (+191 px od środka,
przy pigułce sięgającej ±84 px) wypadłby poza region wejściowy okna, kompozytor
wysłałby „pointer leave" i wyspa zwinęłaby się pod ręką.

### Hover składa się z trzech źródeł

Qt dostarcza hover **tylko najwyższemu elementowi, który go przyjmuje**.
`HoverHandler.blocking: false` tego **nie** zmienia, wbrew nazwie właściwości.

Dlatego `hoverArea` (podkładka w rozmiarze zasięgu) leży **pod** wyspą, a stan kursora
to suma trzech źródeł:

```qml
readonly property bool pointerInside: areaHover.hovered || controlsHovered || pillHover.hovered
```

Przycisk pod kursorem przejmuje hover na wyłączność i podkładka przestaje go widzieć.
Bez sumowania wyspa zwijałaby się w chwili najechania na przycisk. **Każdy nowy
`IslandButton` musi trafić do `controlsHovered`.**

Trzecie źródło to `pillHoverArea` — podkładka pigułki rozmowy. Żyje przez **całą**
rozmowę (szerokość 0 poza nią), także gdy wyspa jest rozwinięta i pigułka schowana.
Prawy koniec pigułki wystaje poza zasięg rozwiniętej wyspy (±220 px); gdyby podkładka
znikała z pigułką, kursor na jej końcu wypadałby poza maskę → zwinięcie → pigułka
wraca pod kursor → rozwinięcie, w kółko. Maska okna bierze tę podkładkę przez
`Region { item: pillHoverArea }` — `Region.item` nie ma `enabled`, stąd sterowanie
szerokością.

Kółko obsługuje `WheelHandler` na samej wyspie, **nie** na `hoverArea` — podkładka
leży pod spodem i zdarzenia by do niej nie doszły. `MouseArea` bez `onWheel` przepuszcza.
`ListView` (łączność, powiadomienia) przyjmuje kółko tylko wtedy, gdy może się
w tę stronę przesunąć — na granicy (lista u góry + kółko w górę) `Flickable`
zdarzenie **odrzuca** i poleciałoby do wyspy jako zmiana karty. Dlatego kontener
każdej listy ma własny `WheelHandler` (`target: null`), włączony tylko gdy lista
ma co przewijać: dostaje zdarzenie po liście i je połyka. Gdy lista mieści się
w całości, kółko przełącza karty jak wszędzie indziej.

Wysokość okna (`implicitHeight`) jest wyprowadzona z najwyższej karty plus zapas
na przestrzelenie sprężyny i pasek transferu — nie wpisuj jej na sztywno, bo
wyższa karta wygląda wtedy na uciętą od dołu.

Karta w osobnym pliku (`ConnectivityCard.qml`) wystawia jedno `hovering`, które
wyspa dolicza do `controlsHovered`. Wiersze listy liczą hover **licznikiem**
(`hoveredRows`), nie OR-em po delegatach — delegaty powstają i giną, więc stałe
powiązanie nie miałoby do czego się przypiąć; delegat niszczony w trakcie hovera
musi licznik zmniejszyć (`Component.onDestruction`), inaczej wyspa nigdy się nie zwinie.

Objaw pomyłki w tym miejscu jest mylący: **kliknięcia działają, hover nie** — goły
`Item` nie przyjmuje klawiszy myszy, więc naciśnięcia przelatują niżej, a hover nie.

### Nakładki (Wi-Fi, Bluetooth) i klawiatura

`overlayMode` (`""` | `"wifi"` | `"bluetooth"`) przełącza wyspę w tryb nakładki:
pasek kart gaśnie, a `expandedWidth/Height` idą na `overlayWidth × overlayHeight`
(620 × 360). Panel żyje w `Loaderze`, więc powstaje dopiero przy otwarciu.

**Nakładka NIE jest kartą karuzeli i nie może nią zostać.** Jako karta byłaby
kolejną pozycją listy, na którą wjeżdża się kółkiem — a kółko nad formularzem
należy do jego list, i karta przejeżdżająca obok w trakcie wpisywania hasła
zabrałaby formularz spod ręki. Dlatego nakładka zastępuje cały pasek kart;
`overlayHeight` wchodzi tylko do `maxCardHeight` (wysokość okna ma być stała).

Rzeczy, które trzeba wyłączyć na czas nakładki, bo inaczej gryzą się z formularzem:
`WheelHandler` wyspy (kółko należy wtedy do list panelu), przestawianie karty w `onPointerInsideChanged` oraz `showNotice` /
`showCardNotice` — wyskakująca karta powiadomień w trakcie wpisywania hasła
zabrałaby wyspę spod ręki.

**Klawiatura.** `WlrLayershell.keyboardFocus`: `Exclusive` przy otwartej nakładce,
`None` poza nią. `OnDemand` **nie wystarcza** — daje klawiaturę dopiero po
kliknięciu w powierzchnię, a pole formularza bierze kursor samo (`fPsk.take()`)
i wtedy nie dostałoby ani znaku. Ukrycie wyspy (`hiddenByUser`) musi zamykać
nakładkę: schowane okno z `Exclusive` zjadałoby wszystkie klawisze.

**Klik poza wyspą zamyka nakładkę.** `Exclusive` w Hyprlandzie odcina mysz od
reszty ekranu: kliknięcia poza wyspą nie dostaje nikt, ani pasek PluDE, ani
okna, ani `HyprlandFocusGrab` (zmierzone wirtualnym wskaźnikiem; grab dodatkowo
sam się zdejmował przy przełączeniu na `Exclusive`). Łapiemy je więc sami:
okno jest **zawsze** na cały ekran (`anchors.bottom`), przy nakładce maska też,
a `outsideCatcher` pod treścią zamyka ją kliknięciem poza kształtem wyspy.
Rozciąganie okna tylko na czas nakładki przestawiało powierzchnię w trakcie
animacji otwarcia (klatka 42–84 ms). Klik w pasek PluDE też trafia w wyspę,
więc drugi klik w Wi-Fi zamyka nakładkę. Przez 400 ms po takim zamknięciu
`toggleOverlay` z IPC jej nie otwiera (gdyby pasek jednak dostał klik).

**Panel nakładki** buduje `Loader` asynchronicznie i niszczy dopiero
`overlayLingerMs` po zamknięciu (`shownMode`). Synchronicznie budowa
`WifiPanel` zatrzymywała pierwszą klatkę otwarcia na 145–195 ms, a zniszczenie
klatkę zamknięcia na ~100 ms, i animacja przeskakiwała.

`Escape` obsługuje `FocusScope` (`overlayHost`), nie Loader — `TextInput` nie
połyka `Escape`, więc klawisz idzie w górę drzewa i trafia tam nawet wtedy, gdy
kursor klawiatury siedzi w polu.

**Pole tekstowe jest źródłem prawdy dla swojej zawartości.** `text: panel.cośTam`
plus `onTextChanged: panel.cośTam = text` wygląda niewinnie, ale `TextInput`
zmienia swój tekst sam i pierwszy wpisany znak **zrywa powiązanie** — od tej
chwili wyzerowanie właściwości nie czyści już pola. Formularze czytają więc
`fPsk.text` wprost, a `resetFields()` przypisuje do pól. Listy wyboru i checkboxy
mogą trzymać stan na zewnątrz, bo (jak `IslandSwitch`) swojego nie ruszają —
`IslandDropdown` celowo **nie** ustawia sobie `value`, tylko zgłasza `picked`.

**Rozwinięta lista wyboru musi wyjść poza formularz.** `z: 100` nie wystarcza
z dwóch niezależnych powodów (oba zmierzone na formularzu 802.1X): `z` działa
tylko między rodzeństwem, więc pola deklarowane po liście i tak rysowały się na
niej, a przewijany formularz ma `clip: true`, którego `z` nie omija — lista
wychodziła przycięta i przezroczysta. Dlatego `IslandDropdown` przyjmuje
`menuParent` (warstwa `menuLayer` na końcu `WifiPanel.qml`, poza `Flickable`),
a pozycję liczy `mapToItem` w chwili otwarcia, z odbiciem do góry, gdy pod
spodem brakuje miejsca. `mapToItem` **nie jest powiązaniem**, więc przewinięcie
formularza zamyka listę (`onContentYChanged`) zamiast zostawiać ją w powietrzu.

Przyciski akcji siedzą **poza** `Flickable` formularza, przypięte do dołu:
formularz 802.1X ma osiem pól i jest wyższy niż nakładka (~548 px przy 360 px
miejsca), więc w środku przewijanego obszaru „Połącz" wypadałby pod krawędź.

### BluetoothService (adapter + agent parowania)

Singleton nad `bt_agent_bridge.py`, ale trzyma też adapter, `rfkill` i mapowanie
ikon BlueZ — karta łączności i nakładka mają pokazywać dokładnie to samo, a
wcześniej obie miały własną kopię tej logiki.

- **Bez agenta parowanie nie działa.** Quickshell daje `device.pair()`, ale nie
  daje agenta; BlueZ nie ma wtedy kogo zapytać o PIN i zwraca od razu
  `AuthenticationCanceled`. Zdolność `KeyboardDisplay` (najszersza) — węższa
  kazałaby BlueZ-owi parować „just works" i cicho obniżała bezpieczeństwo.
- Metody agenta są **asynchroniczne** (`async_callbacks`): wywołanie D-Bus
  zostaje otwarte, a odpowiedź idzie dopiero po kliknięciu w wyspie. Inaczej
  metoda musiałaby zwrócić wartość od razu, czyli zgadywać za użytkownika.
- Rejestracja żyje w procesie `bluetoothd` — po jego restarcie (`Release()`,
  `NameOwnerChanged`) trzeba zarejestrować się **od nowa**, inaczej parowanie
  cicho przestaje działać aż do restartu wyspy.
- `display-pin` / `display-passkey` mają `id: 0` i **nie czekają na odpowiedź** —
  kod przepisuje się na urządzeniu.
- Zamknięcie panelu w trakcie pytania musi być **odmową** (`dismiss()`), nie
  zniknięciem: inaczej po stronie BlueZ wisi otwarte wywołanie do jego timeoutu.
- Pytanie potrafi przyjść, gdy parowanie zaczyna urządzenie — wyspa otwiera
  wtedy nakładkę sama, ale tylko gdy żadna nie jest otwarta (wyrwanie panelu
  Wi-Fi skasowałoby wpisywane hasło).
- **Testu nie da się zrobić na magistrali systemowej**: polityka przepuszcza
  wywołania `Agent1` tylko od `bluetoothd` (dostajesz „Access denied"). Agenta
  sprawdza się na `dbus-run-session`, na KOPII skryptu z `SystemBus` podmienioną
  na `SessionBus` — pamiętaj wtedy zaślepić `device_info`, bo `GetAll` na
  nieistniejącym `org.bluez` blokuje pętlę agenta aż do timeoutu.

### Kolejność i nazwy urządzeń Bluetooth

`BluetoothService.sortedDevices` to jedyna lista, z której korzystają karta
i nakładka: **połączone na górze**, potem sparowane, potem reszta, w grupach
alfabetycznie (sortowanie po samym sygnale przestawiałoby wiersze pod kursorem).
`pairedDevices` to jej podzbiór dla karty.

**Bezimiennym urządzeniom BlueZ wstawia w nazwę ich własny adres, ale
z MYŚLNIKAMI** (`07-2A-34-13-BE-04`), podczas gdy `device.address` ma
dwukropki. Dlatego pierwotne `name !== address` **nigdy nie trafiało** —
objawiało się listą pełną surowych adresów. Zmierzone przy skanowaniu:
24 urządzenia z BlueZ, z czego tylko 6 miało prawdziwą nazwę; resztę
odsiewa `hasRealName()`, który normalizuje separatory i zna jeszcze jeden
zastępnik, dosłowne `LE_UNKNOWN`.

Filtrowanie siedzi w **modelu**, nie w delegacie: delegat o zerowej wysokości
dalej liczy się do `count`, więc podpowiedź „Szukam urządzeń…" nie pokazałaby
się przy liście złożonej z samych zastępników.

### NetworkService (Wi-Fi) i nm_connect.py

`Quickshell.Networking` umie mało: `connectWithPsk(psk)` dla sieci **widocznej**,
i tyle. `connectWithSettings()` chce `NMSettings`, którego **nie da się utworzyć
z QML** — typ nie jest eksportowany (sprawdzone w `qmltypes`). Sieć ukryta,
802.1X i „łącz automatycznie" muszą więc iść po D-Bus do NetworkManagera.

- Podział: sieć **znana** → `network.connect()` (nie zakłada drugiego profilu
  obok istniejącego), sieć **nowa** → `nm_connect.py` z pełnym formularzem.
- **Sekrety idą stdin-em, nie w argv.** `/proc/<pid>/cmdline` czyta każdy proces
  tego samego użytkownika — `nmcli ... password X` wystawiłby hasło. Pomocnik
  czyta JSON do EOF, więc po `write()` trzeba ustawić `stdinEnabled = false`,
  a po wyjściu procesu przywrócić na `true` (Process jest jeden na wszystkie
  próby i zamknięte stdin zostałoby zamknięte na zawsze).
- `ssid` musi być **tablicą bajtów** (`dbus.ByteArray`), nie stringiem — sieci
  nie zawsze są poprawnym UTF-8, a NM odrzuci zły typ.
- `ok: true` z pomocnika znaczy tylko, że NM **przyjął** zlecenie. Czy hasło było
  dobre, widać dopiero po stanie sieci (`connectionFailed`, `connected`).
- `pendingNetwork` jest **wyprowadzone** z `busySsid`, nie przypisywane: przy
  sieci ukrytej obiekt sieci jeszcze nie istnieje w chwili zlecenia i ręczne
  przypisanie zostawiłoby `null` na zawsze — czyli żadnego „złe hasło", tylko
  timeout.
- `scannerEnabled` włączamy **tylko przy otwartym panelu** — ciągłe skanowanie
  przerywa transmisję na karcie. Zmierzone: bez skanera widać 1 sieć (połączoną),
  ze skanerem 15.

### Wybór odtwarzacza MPRIS

Przeglądarki wystawiają **dwa** wpisy MPRIS dla jednej karty (surowy Brave i
`plasma-browser-integration`), z czego jeden bywa pusty. Kandydaci są punktowani:
gra (4) + ma tytuł (2) + ma okładkę (1), remis wygrywa wcześniejszy. Nie zmieniaj
tego na „pierwszy z listy" ani „pierwszy grający".

### Podgląd okładki

Klik w okładkę na karcie muzyki (`artPreview`) rozciąga ją na całą wyspę
(`artPreviewSize` × `artPreviewSize`, kwadrat). Jak nakładka — **nie jest kartą**,
tylko podmienia `expandedWidth/Height` i gasi `cardStrip`. Zamyka go klik
w podgląd, zwinięcie wyspy i każda zmiana `currentKey` (kółko, powiadomienie).

- Podgląd **nie może być węższy niż karta muzyki** (440): okładka leży na jej
  lewym skraju (−206…−134 px od środka) i kursor, który w nią kliknął, wypadłby
  poza maskę — wyspa zwinęłaby się w chwili otwarcia.
- Lot okładki interpoluje między jej miejscem na karcie a całą wyspą. Punkt
  startowy to **suma `x`/`y` rodziców** (`cardStrip` → `musicSlot` → `musicCard`
  → `musicRow` → `musicArt`), nie `mapToItem` — ten nie jest powiązaniem, a obie
  strony ruszają się w trakcie animacji wyspy.

### Kolor widma z okładki

Słupki widma (i zapasowa kropka) grają w kolorze okładki (`spectrumColor`),
na pauzie są szare, bez okładki zielone (`spectrumFallbackColor`).
`ColorQuantizer` Quickshella czyta **tylko pliki lokalne** — okładkę Spotify
(`https://i.scdn.co/...`) odrzuca z `Failed to load image`. Dlatego niewidoczny
`artSampler` (`Image`) wczytuje okładkę, `grabToImage` zapisuje ją do
`$XDG_RUNTIME_DIR/quickshell-island-art.png` (działa przy `visible: false`),
a kwantyzator dostaje plik z `?numer` w URL-u, żeby ta sama ścieżka wczytała
się od nowa. Median cut daje kubełki o podobnej liczności, więc z palety
wygrywa kolor o największej chromie, dociągany potem do czytelnej jasności.
Pas bez wyraźnego koloru bierze **średnią jasność pasa**, nie biel: stała
jasność 0,88 robiła z ciemnej okładki z odrobiną bieli całe białe słupki.
W szarym pasie przenosi się chromę, nie nasycenie HSL — prawie czarny kolor
ma w HSL zawyżone nasycenie i po rozjaśnieniu wychodził fioletowy.

Każdy słupek ma kolor swojego pionowego pasa okładki (`barColors`, jeden
`ColorQuantizer` z `imageRect` na słupek). `imageRect` jest w pikselach
**pliku**, a zrzut ma rozmiar fizyczny: `grabToImage(…, Qt.size(64, 64))` daje
109 px przy skali 1,7. Szerokość pasa bierze się więc z wczytanego pliku
(`artSample.implicitWidth`), nie z 64. Akcent całej okładki (`spectrumColor`)
zostaje dla kropki zapasowej i jako kolor słupka, którego pas nie jest jeszcze
policzony.

### CavaService

Singleton nad podprocesem `cava` w trybie `raw` (Quickshell nie ma własnego FFT).
Cztery rzeczy, które trzeba tu wiedzieć, bo każda kiedyś zepsuła wizualizację:

- `channels = mono` w `[output]` — przy stereo cava wymaga parzystej liczby słupków.
- Polecenie kończy się na `exec cava`, żeby podmienić powłokę. Bez tego Quickshell
  ubija `sh`, a cava zostaje sierotą.
- Cava potrafi wypluć na stdout sekwencję tytułu terminala, więc parser waliduje
  każdą ramkę i pomija skażone.
- **Własnego zatrzymania nie da się poznać po kodzie wyjścia.** SIGTERM od
  Quickshella daje `exitCode 15` / `CrashExit`, nie do odróżnienia od awarii. Serwis
  trzyma jawną flagę intencji (`stopCava()`).

Proces chodzi tylko gdy coś gra, z 5 s karencji. Po dwóch prawdziwych awariach
`available` idzie na `false` i wyspa wraca do zwykłej kropki statusu.

### DiscordService

Singleton nad `discord_bridge.py` (Python), bo `Quickshell.Io.Socket` pisze i czyta
tylko tekst, a Discord RPC to ramki binarne `[op u32le][len u32le][json]`. Mostek
rozmawia z QML JSON-em linia po linii: na stdout pełne migawki stanu (`type:"state"`)
i logi, na stdin komendy `mute` / `deafen` / `leave`.

- Sekrety w `~/.config/PluDynamicIsland/discord.json`, token obok. Celowo poza
  projektem. Nie echować sekretu ani tokena do logu / rozmowy.
- Mostek **nie kończy się** po rozłączeniu z Discordem — sam czeka i łączy ponownie.
  Kod wyjścia `3` = brak konfiguracji, serwis wtedy nie restartuje. Inne kody →
  licznik awarii jak w cavie, z tą samą pułapką `exitCode 15` od SIGTERM.
- `POST /oauth2/token/rpc` (`rpc_token`) zwraca `404` — Discord go wycofał. Realna
  ścieżka to okno zgody w Discordzie przy pierwszym uruchomieniu.
- Cloudflare odrzuca domyślny UA `urllib` (`403`, error 1010) — mostek ustawia własny.
- Stan początkowy mute/deafen z `GET_VOICE_SETTINGS` po uwierzytelnieniu.
- Rozmowa prywatna (typ kanału 1 / 3, bez `guild_id`) ma w RPC pusty `name` —
  `channelName` to wtedy rozmówcy z `voice_states` (`nick`), śledzeni przez
  `VOICE_STATE_CREATE/DELETE` (subskrybowane tylko dla prywatnych). Kto wyszedł,
  zostaje w nazwie do końca rozmowy; nikt jeszcze nie wszedł → „Rozmowa prywatna".
- Pigułka rozmowy: nazwa na zmianę z czasem co `pills.voiceSwapMs` (0 = nazwa
  przez godzinę, potem sam czas). Po godzinie sekundy tylko przy
  `loopAnimations`. Przejście to `voiceSwap.phase`, nie `RollingText` — ten
  animuje każdą zmianę tekstu, a czas zmienia się co sekundę. Szerokość
  pigułki jest interpolowana fazą (zmierzone zrzutami: 130 → 94 px płynnie).
- Test mostka bez wyspy: `python3 discord_bridge.py` (stdin EOF kończy go czysto).
  Discord musi działać, żeby cokolwiek zobaczyć — sprawdź `ls $XDG_RUNTIME_DIR/discord-ipc-*`.

### AirPodsService

Singleton nad `airpods_bridge.py` — protokół Apple AAP po L2CAP (PSM `0x1001`,
`SOCK_SEQPACKET`), którego Quickshell nie otworzy. Mostek chodzi stale, pilnuje
BlueZ przez D-Bus (UUID usługi AAP w `UUIDs` urządzenia) i sam otwiera/zamyka
kanał. Na stdout pełne migawki `type:"state"` tylko przy zmianie, na stdin
`{"cmd":"mode","value":"off|anc|transparency|adaptive"}`.

- Pakiet ucha podaje słuchawkę główną/drugą, nie L/P. Mapowanie: pierwsza
  słuchawka w pakiecie baterii = główna. Surowe bajty ucha są przeliczane przy
  każdej baterii, bo główna może się zamienić.
- `connected` znaczy „słuchawki odpowiedziały”, nie „gniazdo otwarte”. Kanał
  potrafi zostać przyjęty i milczeć w nieskończoność (zmierzone po połączeniu
  w trakcie zestawiania A2DP: 30 min bez bajtu). Po `SILENCE_TIMEOUT_MS`
  ciszy mostek zamyka kanał i ponawia, bez ogłaszania połączenia, więc
  karta nie miga.
- Bateria `255` i status `04` = brak odczytu; trzymamy ostatni z `live: false`.
- `arrived()` nie strzela dla połączenia zastanego przy starcie
  (`startupGraceMs`) — instancja przeładowuje się na żywo i każda edycja
  rozwijałaby wyspę.
- Pauza po wyjęciu: serwis emituje `earsChanged(przed, po)` tylko przy
  prawdziwym przejściu (pierwszy odczyt ucha po połączeniu się nie liczy),
  a pauzuje/wznawia wyspa, bo to ona wybiera odtwarzacz. Warunek
  `routedHere` = nazwa domyślnego sinka zawiera adres słuchawek z `_`.
  Ustawienie `autoPause` w `airpods.json` (FileView + JsonAdapter; brak pliku
  → zapis domyślnych).
- Klik w nóżkę: słuchawki wysyłają każde wciśnięcie jako osobne AVRCP
  play/pauza (gestu nie liczą same). Mostek rejestruje w BlueZ odtwarzacz
  (`Media1.RegisterPlayer`) tylko na czas sesji AAP — wtedy AVRCP omija
  uinput i KDE — liczy wciśnięcia (`STEM_GAP_MS`) i wysyła
  `{"type":"media","action":...}`; wykonuje wyspa (`onMediaAction`), stan
  odtwarzania wraca do mostka przez `AirPodsService.playing`.
- Połączone **samodzielnie** (wyjęte z etui) AirPodsy zestawiają AAP i AVRCP,
  ale nie A2DP — `Connected=true`, a wyjścia w PipeWire brak (w logu
  bluetoothd nie ma wtedy `load_remote_sep`). Mostek 5 s po połączeniu szuka
  `MediaTransport1` pod ścieżką urządzenia i bez niego woła
  `ConnectProfile(A2DP Sink)`, asynchronicznie, do 3 prób.
- Test zmiany trybu **przełącza słuchawki na uszach użytkownika** — uprzedź go
  i przywróć tryb po pomiarze.

### PrivacyService (ekran, mikrofon, kamera)

Dawny `ScreencastService`. Singleton nad `pw-dump -m` (tryb monitora PipeWire)
i `camera_watch.py`. Wystawia `screenActive/screenApp/screenElapsedSeconds`
(pigułka udostępniania), `micApps`/`micActive`, `cameraApps`/`cameraActive`
(kropka prywatności) i sygnał `started(kind, apps)` (zerknięcie).

- **Mikrofon to link, nie węzeł.** Aktywny link z `Audio/Source*` do
  `Stream/Input/Audio` w stanie `running`. Cava też jest `Stream/Input/Audio`,
  ale podpięta do `Audio/Sink` (monitor wyjścia) — po samej klasie strumienia
  kropka świeciłaby przy każdej muzyce (zmierzone `pw-record` vs cava).
  Pomijane: `stream.monitor` (miernik poziomu) i `privacy.ignoredApps`.
- **Kamery z PipeWire prawie nie widać** — Brave/Chrome/Discord otwierają
  `/dev/video*` wprost. `camera_watch.py`: inotify `IN_OPEN`/`IN_CLOSE` na
  urządzeniach (działa na plikach urządzeń, zmierzone), `/proc/*/fd` dopiero po
  zdarzeniu, 300 ms uspokojenia (jedno `open()` = 4 pary zdarzeń). Holder
  `pipewire` dostaje nazwę z linku `Video/Source` (v4l2) → strumień.
- Udostępnianie ekranu = `Stream/Input/Video` `running`, nie z kamery, odbiorca
  spoza `ignoredScreenApps` (`plasmashell` konsumuje `kwin_wayland` na
  miniatury okien i istnieje stale jako `suspended`).
- `started` milczy przez `startupGraceMs` (3 s) — przeładowanie na żywo
  w trakcie rozmowy dawałoby zerknięcie przy każdej edycji.
- Aktualizacja obiektu z `pw-dump -m` to pełny obiekt (stan + props), nie delta.
  Usunięcie to `{"id": N, "info": null}` — dotyczy węzłów **i linków**.
  Tablice wieloliniowe, granica = samotny `]`.
- Test mikrofonu: `timeout 6 pw-record --target <źródło> /dev/null` (nic nie
  zmienia, ale zapala kropkę także w instancji użytkownika). Kamery bez
  zapalania diody: `open('/dev/video0','rb')` w Pythonie — samo otwarcie, bez
  streamu, wystarcza `camera_watch.py`.
- Pigułka udostępniania jest **czysto informacyjna**: bez podkładki hovera i bez
  regionu w masce. Nie ma karty, którą mogłaby otwierać.
- Nie da się tu zasymulować udostępniania bez portalu: `gst-plugin-pipewire` nie
  jest zainstalowany, `ffmpeg` nie ma wejścia pipewire. Logikę sprawdza się sondą
  wołającą `PrivacyService.applyUpdate([...])` z syntetycznymi węzłami; realny
  test robi użytkownik (serwis loguje `[privacy] start udostępniania: <app>`).

### GlanceService (zerknięcia)

Jedna kolejka dla wszystkiego, co chce na chwilę zająć **zwiniętą** pigułkę:
głośność, jasność, Caps / Num Lock (prio 4), ładowarka (3), mikrofon/kamera (2), koniec komendy i IPC
(1). Wcześniej każde zerknięcie miało własną flagę, timer i piętro w
`restingWidth`, a pigułki obok musiały znać każde z osobna.

- Nowe zerknięcie = jedno `GlanceService.show({...})` w miejscu źródła.
  **Nie** dodawaj własnej flagi do `DynamicIsland` — rozmiar (`glanceWidth`,
  z `glanceRow.implicitWidth`), chowanie pigułek (`restingWide`) i wygaszanie
  zegara idą już z `glanceShown`.
- Ten sam `key` = podmiana na miejscu; brak `key` = każde osobno (dwa terminale
  kończące naraz). `waitMs: 0` = teraz albo wcale.
- Wyparte wraca z **resztą** czasu (`shownAt`), poniżej `minRemainingMs` wcale —
  z pełnym czasem komenda wyparta dwa razy była na ekranie trzy razy.
- `suppressed` ustawia wyspa (`Binding`: rozwinięta albo schowana): zdejmuje
  bieżące, kolejka czeka.
- `glanceView` trzyma ostatnie zerknięcie do rysowania — po `current = null`
  treść musi przetrwać wygaszanie.
- Treść ma szerokość DOCELOWĄ i `x` od docelowej, nie `centerIn`: kropka
  prywatności zabiera prawy margines (`glanceDotSpace`), bez tego dotykała
  wartości („mikrofon●", zmierzone zrzutem).
- IPC (`shell.qml`): `glance icon title value`, `commandDone cmd code secs`
  (woła `integrations/island.zsh`, który sam filtruje próg, Ctrl+C i programy
  interaktywne — żeby nie odpalać `qs` po każdym `ls`).

### TimerService + ClockCard (minutniki KClock)

Wyspa nie ma własnych minutników: `kclock_bridge.py` (python-dbus) czyta
i steruje `kclockd`, `TimerService` liczy pozostały czas, `ClockCard.qml`
(karta zegara, `hovering` w `controlsHovered`) i `timerPill` pokazują.

- `kclockd` wysyła **sygnały Qt** (`runningChanged`…), nie `PropertiesChanged`,
  mimo *emits-change* w introspekcji.
- `kclockd` **sam się zamyka**, gdy nic nie odlicza (`/Utility canExit`),
  i wstaje z aktywacji. Świeżo aktywowany ma nazwę przed `/Timers`
  (`UnknownObject`) — mostek ponawia. Lista po zniknięciu nazwy zostaje.
- `timers()` = id ścieżki, `removeTimer` = `uuid()` w klamrach.
  `addTimer(i length, s label, b looping, s commandTimeout, b running)`.
- Komenda trafiona w zamykanie kclockd → `ServiceUnknown` „not activatable”;
  mostek ponawia raz. Proxy tworzone przy każdym wywołaniu
  (`introspect=False`): stare trzyma nazwę unikalną martwego procesu,
  a introspekcja świeżo aktywowanego sypała `UnknownObject` na stderr.
- Usunięcie: sygnały minutnika przychodzą, gdy obiekt jeszcze istnieje
  (odczyt widzi go dalej) — `timerRemoved` zdejmuje go z listy od razu.
- Wybierak nowego minutnika (`adding`) zamyka zejście z karty (`active`
  z wyspy). Plusik w lewym górnym rogu, bo prawy zajmują przyciski listy;
  zegar na szerokiej karcie ma 26 px, przy 30 zaczynał się pod plusikiem.
- Pozostały czas: `endsAt` (z `timeCompleted`) przy odliczaniu,
  `length − elapsed` na pauzie. `SystemClock` tyka tylko, gdy coś odlicza.
- Model karty to tablica z mostka podmieniana przy każdej zmianie, więc
  delegaty giną po każdym kliknięciu — hover liczony licznikiem z
  `Component.onDestruction`, jak w karcie łączności.
- `left` w delegacie **nie wolno** — to FINAL właściwość `Item` (linia
  kotwicy); błąd ładowania wywalił całą konfigurację.
- Lista ma 14 px marginesu na dole — z czasów, gdy kropki stron karuzeli
  siedziały 6 px nad dołem wyspy i nachodziły na ostatni wiersz. Dziś kropki
  są pionowo przy prawej krawędzi (4 px od przycisków minutników).
- **Testy zmieniają KClock użytkownika.** Minutnik testowy dzwoni na jego
  głośnikach. Do wyglądu: syntetyczna `priv.timers` w KOPII `TimerService`
  z wyłączonym `proc`. Powiadomienia: kopia na `dbus-run-session` +
  `notify-send -h string:desktop-entry:org.kde.kclockd -h
  string:x-kde-eventId:timer` (z wyłączonym mostkiem — inaczej aktywuje drugi
  `kclockd` na prywatnej magistrali, z tym samym plikiem konfiguracji).

### HudService (jasność, Caps Lock)

`hud_bridge.py`: jasność z `org.kde.ScreenBrightness` (PowerDevil, też DDC;
sygnał osobno per ekran) albo inotify na `/sys/class/backlight/*` poza KDE;
Caps / Num Lock z `/sys/class/leds/*::capslock` / `*::numlock`, odpytywane co 150 ms (dioda nie
zgłasza zmian, a `/dev/input` wymaga grupy `input`). Pierwszy stan Caps
Locka ma `initial: true` i nie daje zerknięcia — tylko ikonkę w pigułce.
Test jasności: `AdjustBrightnessStepWithContext uus 2 1 "ctx"` i z powrotem
`3 1` (zmienia monitor użytkownika na chwilę).

### NotificationService (powiadomienia + transfery plików)

Dwa mechanizmy, oba w tym singletonie:

- **Powiadomienia**: wbudowany `NotificationServer` Quickshella, wyspa jest demonem
  **zamiast Plasmy**. Quickshell nie umie wyrwać nazwy `org.freedesktop.Notifications`
  zajętej przez Plasmę i po nieudanej próbie nie ponawia — dlatego serwer siedzi
  w `Loader` i jest ładowany dopiero, gdy `dbus-send NameHasOwner` powie, że nazwa
  jest wolna (użytkownik musi wyłączyć aplet powiadomień w zasobniku Plasmy).
- **Transfery** (`org.kde.JobViewServer`, Dolphin/pobieranie): `kde_jobs_bridge.py`
  (python-dbus), bo Quickshell nie wystawia własnych obiektów D-Bus. Nazwy bierze
  z kolejkowaniem — przejmuje je sam, gdy Plasma zwolni. Protokół: V1/V2 `requestView`,
  `JobViewV2` (metody `setX`) i `JobViewV3` (`update(a{sv})`, `terminate(u,s,a{sv})`).
  Nazwę trzyma też **menedżer zadań** Plasmy (`[Jobs] InTaskManager`), więc
  zwykle jej nie dostaje — wtedy `JobWatcher` podgląda ruch do Plasmy przez
  `BecomeMonitor` (bez anulowania). Stan i protokół zadania są w klasie `Job`
  wspólnej dla obu trybów; `JobView` to tylko jej twarz na D-Bus.

Pułapki:

- python-dbus szuka metody po **nazwie atrybutu klasy**, potem po interfejsie —
  `terminate`/`requestView` w dwóch wersjach muszą być w klasie bazowej i pochodnej
  (wyszukiwanie po MRO). Sygnały: nazwa z `__name__` w chwili dekoracji.
- `kioclient copy` **nie rejestruje** zadań w JobViewServerze — do testów jest
  bezużyteczny. Protokół sprawdza się fałszywym klientem na `dbus-run-session`;
  tam też testuje się serwer powiadomień z `notify-send`, bez ruszania Plasmy.
- Test end-to-end wyspy na prywatnej magistrali **i tak pokazuje okno na ekranie
  użytkownika** (Wayland jest wspólny) — nakłada się na jego wyspę i użytkownik
  potrafi w nie kliknąć w trakcie pomiaru. Uprzedź go albo licz się z tym w odczycie.
- Ikony z motywu (`image://icon/...`) ładowane przez `Image { asynchronous: true }`
  dają „Cannot create children for a parent that is in a different thread" — dostawca
  nie jest wątkowo bezpieczny. Karta ładuje je synchronicznie.
- `Notification.image` dla podpowiedzi `image-path` ze ścieżką to
  `image://icon//usr/…/x.png` — dostawca `image://icon` nie ładuje plików.
  `resolveIcon` odwija to do `file://`. Nazwa z motywu (`image://icon/dialog-information`)
  ładuje się normalnie.
- Powiadomienia minutników KClock (`timer` co sekundę, `timerFinished`)
  są połykane, póki `TimerService.shownOnIsland` — śledzone, ale bez wpisu
  i bez wyskakiwania (odrzucone kclockd dostałby jako zamknięte).
- **Nie wygaszaj powiadomień** (`expire()`), dopóki wpis jest w historii.
  Zamknięcie zabiera powiadomieniu akcje, a akcja `default` to jedyne, co
  przenosi aplikację do właściwej rozmowy — bez niej klik otwiera aplikację
  „od zera". `popupDuration` odmierza tylko zejście dymka z karty. Zamykamy
  przy zdjęciu wpisu, wypadnięciu poza `historyLimit` i przy czyszczeniu
  historii; po `invoke()` Quickshell zamyka powiadomienie sam.
- Przycisk „otwórz aplikację" w historii **najpierw podnosi okno**, a `execute()`
  jest dopiero fallbackiem. `DesktopEntry.execute()` na działającej aplikacji nie
  robi nic widocznego (Discord otwarty → klik nie dawał fokusu), a aplikacji bez
  pojedynczej instancji otworzyłby drugie okno. Okna nie da się ruszyć z QML:
  KWin nie wystawia `wlr-foreign-toplevel-management` (`ToplevelManager` widzi
  zero okien), więc robi to `window_activator.py` przez D-Bus KWina —
  `/WindowsRunner` `Match`/`Run` plus `/KWin` `getWindowInfo` do weryfikacji.
  `Match` trafia też w **tytuł** okna, więc bez tej weryfikacji klik w powiadomienie
  Discorda podniósłby kartę przeglądarki z „Discord" w tytule.
- `DesktopEntries` skanuje **asynchronicznie i dopiero przy pierwszym dotknięciu**:
  pierwszy odczyt zwraca 0 wpisów i zarazem rozpala skan, komplet jest ~1,5 s
  później. Dlatego aplikacja źródłowa wpisu historii (przycisk otwierania)
  rozwiązuje się przy wyświetlaniu wiersza, a nie przy zapisie, a powiązanie
  idzie przez `NotificationService.appCount` — samo wołanie funkcji nie jest
  zależnością i nigdy by się nie przeliczyło.
- **Wpis podany przez delegat `ListView` to KOPIA**, nie ten sam obiekt: model
  jest tablicą JS, przechodzi przez `QVariant` i delegat dostaje odtworzony
  obiekt (`modelData === history[0]` daje `false` — zmierzone). Dlatego wpisy
  mają `id` nadawane w jednym miejscu (`pushHistory`) i `removeEntry` szuka po
  nim; porównanie tożsamości nie trafiało nigdy i kliknięcie po prostu nic nie
  kasowało. Objaw myli, bo QObject-y w kopii (`notification`, `action`)
  przeżywają konwersję jako wskaźniki — **otwieranie wpisu działa, usuwanie nie**.
- `action.invoke()` zamyka powiadomienie → lista akcji pustoszeje → **delegat
  Repeatera ginie w trakcie własnego onClicked**, a `card` przestaje istnieć.
  Najpierw zdejmij wpis, potem `invoke()`, a wszystko, czego potrzebujesz, złap
  do zmiennych przed wywołaniem.
- Pasek postępu transferu wisi **pod** wyspą (`jobBar`), poza jej kształtem, z
  `jobBarGap` przerwy; celowo bez regionu w masce. Powiadomienie i start transferu
  robią `showCardNotice`, które pamięta `cardBeforeNotice` i wraca do niej po
  zwinięciu — muzyka (`showNotice`) celowo nie wraca.

### EqualizerService (korektor, lsp-plugins)

Klik w wizualizator obok tytułu na karcie muzyki (`eqToggle`, słupki
z `SpectrumBars`) otwiera `EqualizerPanel` na całej wyspie. Jak podgląd
okładki — **nie jest kartą**: `eqView`/`eqShown` podmienia
`expandedWidth/Height` na `eqWidth × eqHeight` (440 × 250) i gasi `cardStrip`.
Zamyka go strzałka, zwinięcie wyspy i zmiana `currentKey`. Na czas korektora
wyspa wyłącza swój `WheelHandler` (kółko należy do suwaków) i blokuje
`showCardNotice` (przeciągany suwak zniknąłby spod kursora). `eqShown` celowo
**nie** wymaga `hasPlayer` — zamknięcie odtwarzacza nie wyrywa panelu.

- **Smart filter, nie domyślny sink.** `pipewire -c` z `filter-chain`
  i wtyczką LV2 `para_equalizer_x16_stereo`; `capture.props` ma
  `filter.smart = true` bez `filter.smart.target` = WirePlumber wpina filtr
  przed DOMYŚLNE wyjście. Domyślny sink się nie zmienia (zmierzone), więc
  `AudioService.current`, `routedHere` AirPodsów i głośność działają jak bez
  korektora. Po zabiciu procesu strumienie same wracają do urządzenia.
- Wejście filtra to `Audio/Sink`, więc **`AudioService.rebuild` wyklucza je po
  nazwie** (`EqualizerService.sinkName`). `PwNode.properties` niezwiązanego
  węzła są **puste** (zmierzone: 0 kluczy), więc `filter.smart` z nich nie
  przeczytasz.
- Wyłączony = **brak procesu**. Zmiana pasm idzie w locie `pw-cli set-param
  <node.name> Props` (pw-cli przyjmuje nazwę węzła), throttling 40 ms.
  `pw-cli` na nieistniejący węzeł kończy się kodem **0** z „unknown global" na
  stderr — dlatego wysyłka czeka na pojawienie się węzła w
  `Pipewire.nodes` i wtedy dosyła stan.
- Porty LSP: `g_N` liniowo (0,0158–63), nie dB; `q_N` domyślnie **0** —
  trzeba ustawić; `ft_N` = 1 (Bell), pasma 10–15 zostają Off. Nazwy w
  `params` mają prefiks węzła grafu (`eq:g_0`), w `control` configu — nie.
- Brak wtyczki: `pipewire` kończy się od razu kodem 234. Po dwóch takich
  startach `available = false`; `setEnabled(true)` to nowa próba.
- Stan (włączony, pasma, ustawienie, własne) w `equalizer.json` przez
  FileView z `JSON.stringify` (nie JsonAdapter — własne to tablica obiektów),
  obserwowany na żywo; własny zapis wraca przez obserwację i jest odsiewany
  porównaniem z `snapshot()`.
- **Test filtra zmienia dźwięk użytkownika.** Jego instancja czyta ten sam
  `equalizer.json` i — przy włączonym korektorze — trzyma własny `island_eq`.
  Sondy uruchamiaj z kopii z podmienioną ścieżką pliku, inną `sinkName` i
  `filter.smart.target = { node.name = "<wyciszone wyjście>" }`. Poziom
  mierz `pw-record --target <sinkName>_out`, nie z monitora urządzenia —
  nagranie z monitora wyszło bez zmian przy działającym filtrze.

### UpdateService (aktualizacje z gita)

Przy starcie `git fetch origin master` w `Quickshell.shellDir`; commity
`HEAD..origin/master` → `UpdatePanel` na całej wyspie (jak korektor: nie
karta, podmienia `expandedWidth/Height`, gasi `cardStrip`, `WheelHandler`
i `showNotice`/`showCardNotice`). `updateShown` sam trzyma wyspę rozwiniętą
(jest w `expanded`) — pytanie przychodzi bez kursora i zwinięte by przepadło.
Nakładka ma pierwszeństwo.

- **Aktualizacja to przeładowanie na żywo.** Merge podmienia pliki, Quickshell
  przeładowuje się i niszczy starą generację razem z jej `Process` — a ten
  zabija dziecko, czyli gita w połowie checkoutu (`index.lock`, pół drzewa).
  Dlatego `Quickshell.execDetached`, wynik plikiem
  (`$XDG_RUNTIME_DIR/quickshell-island-update.txt`, zapis przez `mv`),
  a stan (`phase`, lista, `tip`) w `PersistentProperties`: wynik czyta już
  nowa generacja. Plik jest **odpytywany** (300 ms), nie obserwowany —
  obserwacja nieistniejącego pliku nie łapie jego powstania.
- `checked` idzie na `true` dopiero po ZAKOŃCZONYM sprawdzeniu: edycja pliku
  w trakcie fetcha ubija proces i nowa generacja ma zacząć od nowa.
  Przeładowanie bez edycji w tym czasie nie sprawdza drugi raz.
- Merge idzie do `tip` (hash, który widział użytkownik), nie do
  `origin/master` po nowym fetchu.
- Odmowy (`dirty`, `ahead`, `branch`) liczy skrypt w chwili „Tak”, nie przy
  sprawdzaniu. `dirty` pomija nieśledzone pliki (`--untracked-files=no`):
  merge ich nie rusza, a kolizję z nowym plikiem z upstreamu git odrzuca
  sam i kończy się to `failed` z jego komunikatem. Na innej gałęzi niż `master`
  sprawdzania nie ma wcale (kod 21) — gałąź robocza to nie nasza sprawa.
- **Testuj na kopii z lokalnym bare repo jako `origin`**, nigdy na tym
  katalogu: „Tak” naprawdę scala, a działająca instancja użytkownika
  przeładuje się razem z nim. W kopii podmień `resultPath` i ścieżkę
  `update.json` (inaczej „Nie” zapisze się w `~/.config`). Zmierzone tak: przeładowanie w trakcie (commit zmieniający QML)
  → nowa generacja kończy na „done”, `ahead` i `dirty` odmawiają, „Nie”
  pomija commit przy drugim starcie.

### AudioService (wyjście dźwięku)

Singleton nad `Quickshell.Services.Pipewire`. Sinki = węzły
`type === PwNodeType.AudioSink` bez `isStream` (strumienie aplikacji mają też bit
Sink). Przełączanie przez `Pipewire.preferredDefaultAudioSink`, WirePlumber
zapamiętuje wybór. Jak Networking, ładuje się **asynchronicznie**: `ready` idzie
na `true` dopiero po kilku sekundach, wcześniej lista jest pusta, a
`defaultAudioSink` to `null`. `nickname`/`description` są dostępne bez
bindowania węzła (`PwObjectTracker`), `audio` (głośność) już nie. Pigułka
`AudioOutputChip` na karcie muzyki jest w dwóch wariantach karty (z odtwarzaczem
i bez), oba wliczone do `controlsHovered`.

Głośność (`audio.volume`, `audio.muted`) wymaga związania węzła
`PwObjectTracker`-em tak samo jak mikrofon — bez tego `audio` jest `null`.
Wiązane jest **tylko bieżące wyjście**, nie wszystkie sinki. Skala to 0–1
liniowo, ta sama co w `wpctl get-volume` (zmierzone: 0,75 po obu stronach) —
nie procenty i nie krzywa sześcienna.

Sterowanie siedzi w `AudioOutputChip`, a nie w osobnym suwaku. Pierwsza wersja
miała własny wiersz i podniosła kartę muzyki ze 118 na 140 px — za dużo.
Zmierzone: kolumna tytułu ma 202 px, a sama pigułka 119, więc na suwak obok
zostawało ~75 px (za ciasno); pigułka z wypełnieniem mieści się w 151 px
i nie kosztuje wysokości. Klik w lewe 22 px wycisza, klik w resztę przełącza
wyjście (MouseArea ikony jest deklarowana PÓŹNIEJ, więc leży na tej większej).
Kółko zmienia głośność i jest **połykane**, żeby nie przeleciało do wyspy jako
zmiana karty.

Obrót kółka trzeba **sumować** do pełnego ząbka (`volumeWheelDelta` = 120),
dokładnie jak przy przewijaniu kart. Pierwsza wersja stosowała cały krok na
KAŻDE zdarzenie i na touchpadzie (tu: `syna2393`) jedno machnięcie palcem —
12 zdarzeń po ~10 jednostek — dawało **+60% zamiast +3%** (zmierzone). Wynik
`stepVolume` jest zaokrąglany do pełnego procentu, inaczej kółko zostawia
wartości w rodzaju 0,4733 i ten sam ruch dwa razy daje inny wynik.

Pigułka to `IslandClip`, nie `Rectangle`: `clip: true` na `Rectangle`
z `radius` przycina PROSTOKĄTNIE i wypełnienie wystawałoby poza zaokrąglone rogi.

`AudioService.volumeNudged()` zgłasza zmianę głośności **spoza wyspy**, a wyspa
pokazuje po nim zerknięcie z paskiem (GlanceService, `key: "volume"`).
Dwie pułapki:

- **Pierwszy odczyt nie jest zmianą.** Po starcie głośność skacze z zera na
  rzeczywistą, a po przełączeniu wyjścia — na głośność innego urządzenia.
  Stąd `knownVolume = -1` jako "brak punktu odniesienia": najbliższy odczyt
  tylko go ustawia. Bez tego wyspa mrugałaby paskiem przy każdym starcie
  i przy każdej zmianie sinka.
- **Pasek nie pokazuje się przy rozwiniętej wyspie** — widać wtedy pigułkę
  wyjścia z tą samą informacją (`waitMs: 0` + `suppressed`).

Pigułka ma wtedy 280 × 44 (`glanceBarWidth` 168 + reszta rzędu).

Mikser (`MixerPanel`, środkowy przycisk na pigułce wyjścia) działa jak korektor:
`mixerView`/`mixerShown` podmienia `expandedWidth/Height` i gasi `cardStrip`,
kółko wyspy i `showCardNotice`. Różnice i pułapki:

- `type === PwNodeType.AudioOutStream` łapie też `island_eq_out`, wyjście
  korektora — odsiane po nazwie. W kopii z inną `sinkName` wyjście **prawdziwego**
  korektora użytkownika wraca na listę; to artefakt testu.
- `properties` strumienia są puste bez wiązania, więc `apps` wymaga
  `mixerActive`. Wiąże `root.expanded`, nie `mixerShown`: wiersze mają stać od
  pierwszej klatki otwarcia, a wysokość nie ma przeskakiwać z 1 wiersza na N.
- Klucz grupy to proces, nie `application.name` (Discord: „WEBRTC VoiceEngine”).
  Java przez OpenAL (`media.role` Game) ma tylko `node.name` = `java`.
- `ListView` buduje delegaty także niewidoczny, a ikony ładują się synchronicznie
  — stąd pusty model przy schowanym panelu. Budowa przy otwarciu: 13–17 ms, więc
  bez `Loadera`.
- Model to `ScriptModel` z **kluczami** (stringi porównują się po wartości), a wiersz
  sam szuka aplikacji. `apps` przelicza się przy każdej zmianie tytułu karty
  w przeglądarce; goła tablica przebudowałaby delegaty pod przeciąganym suwakiem.
- Panel kotwiczony do góry wyspy, nie `centerIn`: wysokość zmienia się razem z listą
  i nie potrzeba drugiej sprężyny na `height`, jak w `UpdatePanel`.
- Suwak ciągnięty do końca wyjeżdża poza wyspę, więc `dragging` wchodzi do
  `hovering` (licznik `heldRows` z `Component.onDestruction` — strumień potrafi
  zniknąć w trakcie przeciągania).
- **Test zmienia głośność prawdziwych aplikacji** — WirePlumber ją zapamięta. Atrapy:
  `pw-play -P '{ application.process.binary="ptest" state.restore-props=false }'
  cisza.wav` (nic nie zostaje w `~/.local/state/wireplumber/stream-properties`,
  sprawdzone), a w kopii
  bezpiecznik w `setAppVolume`/`setVolume`/`cycleSink`, żeby pudło o jeden wiersz
  nie trafiło w Discorda.

Mikrofon systemowy (przełącznik `micSwitch` na karcie Discorda) wycisza **wszystkie**
źródła `AudioSource`, nie tylko domyślne — aplikacja może słuchać innego wejścia
(tu kamera jest domyślna, a wbudowane ALC1220 też żyje). `micOn` = którekolwiek
nie jest wyciszone, więc OFF gwarantuje ciszę. `muted` wymaga związania węzłów
(`PwObjectTracker` na `sources`).

### Obwódka baterii

`batteryRing` w `DynamicIsland.qml`: `Shape` po obrysie zwiniętej pigułki,
długość z `trim.end` (Qt 6.10+), start u góry pośrodku, zgodnie z zegarem.
Źródło to `UPower.displayDevice` — `percentage` jest **0–1** (zmierzone: 0,48
przy `BAT0/capacity` = 48), `ready` przychodzi ~1 s po starcie, bo `upower`
startuje z aktywacji D-Bus. Bez `isLaptopBattery` (desktop) obwódki nie ma.
Jest rodzeństwem wyspy, nie dzieckiem: `IslandClip` rysuje ramkę nad
zawartością. `CurveRenderer`, bo domyślny renderer rysuje łuki łamaną.
Stan zasilania pokazuje kolor (`batteryColor` / `batteryChargingColor` /
`batteryLowColor`). Przy `Charging` (nie `FullyCharged`) linia dodatkowo pulsuje
alfą koloru — `opacity` Shape jest zajęte przez chowanie przy rozwinięciu —
ale **tylko przy `IslandConfig.loopAnimations`** (niżej).

Podłączenie/odłączenie ładowarki (`UPower.onBattery`) to zerknięcie
(GlanceService, `minWidth: powerNoticeWidth`) na `powerNoticeDuration`. Zmierzone: przy starcie `onBattery`
zmienia się **przed** `displayDevice.ready`, stąd `knownPowerSource = -1`
i ignorowanie zmian sprzed `available` — inaczej każdy start na baterii
udawałby odłączenie.

### Efekty (`effects` w konfiguracji)

Osiem ozdobników, każdy z własnym przełącznikiem. Wszystkie jednorazowe, więc
**nie** idą przez `loopAnimations` — nowy efekt w pętli już by musiał.

- **Szklana krawędź** (`glassRim`): `Rectangle` nie umie gradientu na
  ramce, więc to pierścień z dwóch `PathRectangle` w jednej ścieżce
  z `OddEvenFill`, wypełniony gradientem. Rodzeństwo wyspy jak obwódka
  baterii; przy włączonej `IslandClip` ma `border.width: 0`.
- **Poświata** (`musicGlow`): `MultiEffect` z rozmyciem nad `ArtSwap`,
  wystaje poza kartę o `glowBleed`, bo sprężyna wyspy przestrzela (~3%)
  i przy dokładnym rozmiarze mignąłby ciemny pas na brzegu.
- **Fala** (`EventRipple`): pierścienie idą za ANIMOWANĄ geometrią wyspy —
  powiadomienie rozwija ją w tej samej chwili i fala liczona od pigułki
  zostałaby pod nią. `startupGraceMs`, bo przeładowanie na żywo w trakcie
  rozmowy zgłasza `inVoice` od nowa.
- **Kropla** (`LiquidPill`): pigułki leżą POD wyspą (`z: -0.5`) i wypływają
  spod jej krawędzi; pozycję liczy pigułka, właściciel daje `originEdge`
  i `implicitWidth`. Szyjka pęka po odstępie w px, nie po postępie
  animacji — próg z postępu (0,72) przypadał, zanim pigułka wyjechała spod
  wyspy (szczelina otwiera się przy h / (gap + h) ≈ 0,81), i szyjki nie było
  widać. Pigułka odjeżdża ZA miejsce spoczynku (`stretchGap` ≈ 18 px), bo
  szyjka musi pęknąć przed spoczynkiem, a przy zakresie 0–7 px żyła ułamek
  sekundy; potem wraca `OutElastic`. Pęknięcie jest zatrzaskiem
  (`snapped`) — przy chybotaniu pigułka podjeżdża bliżej i szyjka by
  wracała. Kropla jest kryjąca od razu: wygaszanie 220 ms robiło z niej
  szary, półprzezroczysty kształt i całe wypływanie ginęło. Wyspa wracająca z rozwinięcia jest jeszcze szeroka, więc pigułka
  czeka (`originBusy` ← `islandShrinking`). `pillHoverArea` zostaje w miejscu
  spoczynku — `voicePill.implicitWidth` to pełna szerokość, nie animowana.
- **Głębia karuzeli** (`CardSlot`): odległość środka slotu od `stripOffset`
  w jednostkach `pitch` (wysokość slotu + `cardGap` — sloty mają różne
  wysokości, więc nie indeks), więc
  w spoczynku i przy kartach stawianych przez wyspę (bez animacji paska)
  nic się nie dzieje.
- **Kaskada** (`CascadeShift`): to `Translate`, nie `opacity` ani `y` —
  bloki kart mają własne powiązania opacity (okładka chowa się na czas
  podglądu), a `y` ustawiają layouty. Wygaszanie robi `cardStrip.opacity`.
  Startuje z `CardSlot.current`; karty w osobnych plikach dostają `active`.
- **Zmiana utworu**: `ArtSwap` nie obraca sam siebie, tylko wystawia
  `flipAngle` — obrót obrazka wewnątrz płaskiego, zaokrąglonego przycięcia
  wyglądałby jak przesuwanie. Przejście startuje, gdy nowa okładka jest
  wczytana (inaczej mignąłby pusty kwadrat). `art.ready` zastąpiło
  `art.status === Image.Ready`.
  Zmiana w trakcie przejścia **czeka** na jego koniec (`onFinished` woła
  `load()`): tylna warstwa jest wtedy starą okładką na ekranie, a
  `onFinished` ją czyści — wczytywana tam nowa przepadała i przy szybkim
  przełączaniu zostawała poprzednia okładka. Okładki lokalne ładują się za
  szybko, żeby to złapać; odtwarza się serwerem HTTP z opóźnieniem 0,7 s
  (jak okładki Spotify) i serią przełączeń co 900 ms.
  Dwie kolejne pułapki tego samego miejsca: okładka **z bufora** jest
  gotowa już w trakcie przypisania `source`, więc `statusChanged` woła
  `swapNow` sam — drugie wywołanie z `load()` zamieniało warstwy z powrotem
  i obrót kręcił się w kółko ze starą okładką (zmierzone: 24 zamiany
  na 4 zmiany przy skakaniu między dwiema znanymi okładkami). Stąd
  sprawdzenie, czy warstwa wciąż jest tylna. A `Image.source` normalizuje
  url (`%20` wraca jako spacja), więc porównania idą po własnych kluczach
  (`keyA`/`keyB`), nie po `source` — inaczej okładka z zakodowaną ścieżką
  nie zmieniała się wcale.
- **Zegar-licznik** (`RollingDigits`): cyfry tabelaryczne (`tnum`)
  konieczne — przy proporcjonalnych przejście 10 → 11 zmieniałoby
  szerokość zegara w trakcie animacji.
- Na `readonly property` nie da się postawić `Behavior` — błąd ładowania
  całej konfiguracji („is a read-only property").

### IslandConfig (konfiguracja użytkownika)

Singleton nad `~/.config/PluDynamicIsland/config.jsonc` — ustawienia poza
projektem, żeby zmiana nie ruszała gita, a laptop i desktop miały swoje.
Domyślne wartości **i ich opis** są w `config.default.jsonc` w projekcie; ten
sam plik jest szablonem kopii użytkownika (brak kopii → zapis całości,
z komentarzami). Kopia nadpisuje tylko to, co w niej jest.

- **Nowe ustawienie dla użytkownika** = wpis w `config.default.jsonc`
  (z komentarzem) + nazwana właściwość na górze komponentu, czytana z sekcji
  (`readonly property int collapseDelay: IslandConfig.expand.collapseDelay`).
  Typ bierze się z wartości domyślnej; zakres i listę dozwolonych wartości
  dopisz w `ranges` / `choices` w `IslandConfig.qml`, jeśli zła wartość
  potrafi coś zepsuć. Geometria kart i nakładek celowo **nie** jest w konfigu.
- **JSONC, własny parser.** `JSON.parse` z V4 przy błędzie mówi tylko
  „Parse error", bez miejsca, a `JsonAdapter` nie zna komentarzy. Parser
  w `IslandConfig` podaje `plik:linia:kolumna` i zostawia poprzednią
  konfigurację, więc zapis w połowie edycji niczego nie wyzerowuje.
- Plik jest tylko do odczytu z punktu widzenia wyspy — zapis z UI zgubiłby
  komentarze. Pisze do niego strona „Wyspa” w ustawieniach PluDE
  (`~/PluDE/PluSettings/IslandConfigService.qml`), punktowo: podmienia zakres
  jednej wartości w tekście. Zmiana nazwy klucza albo sekcji w
  `config.default.jsonc` = poprawka także tam (`IslandPage.qml`). Stan przełączany w wyspie (`autoPause` AirPodsów) zostaje
  w osobnym pliku z `JsonAdapter`.
- Domyślne ładują się **synchronicznie** (`blockLoading`): komponenty czytają
  sekcje w swoich powiązaniach od pierwszej chwili i bez tego start sypałby
  `Unable to assign [undefined]`.
- Pierwszy zapis kopii idzie przez `Qt.callLater` — `setText` wołane wprost
  w `onLoadFailed` Quickshell gubi („got operation finished from dropped
  operation"). Po zapisie `reload()`: obserwacja pliku, którego nie było,
  nie łapała edycji świeżej kopii (zmierzone).
- `printErrors: false` na pliku użytkownika — brak pliku to pierwszy start,
  a nie `WARN` do licznika w logu.
- **Katalog `~/.config/PluDynamicIsland`** (`IslandConfig.configDir`) — jedno
  źródło ścieżki dla QML; `discord_bridge.py` ma swoją kopię. Dawny
  `~/.config/quickshell-island` (`legacyDir`) opróżniają **właściciele plików**,
  każdy swój w chwili pierwszego odczytu: mostek Discorda przenosi
  `discord.json` i token (`migrate_legacy`, potem `rmdir` pustego katalogu),
  `AirPodsService` przepisuje `autoPause`. Wspólna przeprowadzka z QML
  ścigałaby się ze startem mostków — a zgubiony token to nowe okno zgody.
- Zmiana parametrów cavy (`bars`, `framerate`, `noiseReduction`) restartuje
  proces (`CavaService.restartForConfig`). Przy `bars` trzeba też wyzerować
  `levels` do nowej długości, bo parser odrzuca ramki o złej liczbie słupków.
- Ukryta karta (`cards.hidden`) wypada z `cardKeys`, więc jej indeks to `-1`:
  slot ma `visible: root.cardX >= 0`, a `setCard` i `showCardNotice` odrzucają
  ujemne. Pusta lista kart → awaryjnie sam zegar.

`general.loopAnimations`: `"auto"` (desktop tak, laptop nie,
po `UPower.displayDevice.isLaptopBattery`) | `"on"` | `"off"`.

Każda `Animation.Infinite` w wyspie oddaje klatkę co vsync, a kompozytor
przerysowuje za nią cały ekran. Na laptopie (Intel UHD 630, 4K) puls obwódki
trzymał GPU na 74% zajętości zamiast 11% i lagowało wszystko. Dlatego **każda
nowa animacja w pętli musi mieć `&& IslandConfig.loopAnimations` w `running`**
i `onRunningChanged` przywracające pełną jasność. Wyjątki: wskaźniki pracy
(`busy` w `IslandTextButton`, skanowanie w `BluetoothPanel`) — trwają tylko
tyle, co operacja.

Sondując `IslandConfig`, dotknij go od startu (`property bool x:
IslandConfig.loopAnimations`): singleton powstaje przy pierwszym odwołaniu,
a UPower wczytuje się asynchronicznie — odczyt w tej samej chwili daje
`onLaptop = false` (zmierzone). Sonda zmieniająca konfigurację niech pisze do
pliku w kopii projektu (podmieniony `userPath`), nie do `~/.config` — ten
czyta też działająca instancja użytkownika.

### Karta łączności (Wi-Fi, Bluetooth)

Karta jest **podglądem i szybkim przełącznikiem**; wszystko, co wymaga wpisywania
(hasło do nowej sieci, PIN przy parowaniu), dzieje się w nakładkach, które karta
otwiera sygnałami `openWifi` / `openBluetooth`. Lista na karcie pokazuje tylko
urządzenia **sparowane** — nowe, znalezione przy skanowaniu, są w nakładce razem
z przyciskiem parowania. Adapter, `rfkill` i mapowanie ikon są w `BluetoothService`,
a nie w karcie: wcześniej karta i nakładka miały dwie kopie tej samej logiki.

`Quickshell.Networking` i `Quickshell.Bluetooth` ładują dane **asynchronicznie**:
przez ~1–6 s po starcie `Networking.devices` jest puste, `Bluetooth.defaultAdapter`
to `null`, a tuż po pojawieniu adapter zgłasza przejściowo stan `Enabling`. Wszystko
w karcie musi znosić `null` i chwilowy stan "busy".

- Wyłączony Bluetooth w KDE to **blokada rfkill** (`bluedevilglobalrc:
  bluetoothBlocked=true`), a zablokowany adapter ignoruje `enabled = true`. Włączanie
  idzie przez `rfkill unblock bluetooth` (działa bez roota), BlueZ z AutoEnable sam
  podnosi adapter; wyłączanie to `enabled = false` + `rfkill block`, żeby aplet KDE
  zgadzał się z wyspą.
- Urządzenie znalezione przy skanowaniu znika z BlueZ kilka sekund po jego końcu:
  `modelData` delegatu robi się `null` **zanim** delegat zostanie zniszczony. Delegat
  czyta wszystko przez własne pola z gardą na `null`.
- `adapter.discovering = false`, gdy skanowanie zaczął inny klient (aplet KDE, druga
  instancja), daje ostrzeżenie BlueZ "No discovery started". Nieszkodliwe.
- `device.battery` traktuj jako 0–1 z gardą na 0–100 — dokumentacja Quickshella tego
  nie precyzuje, a żadne sparowane tu urządzenie nie zgłasza baterii, więc nie było
  jak zmierzyć.
- `modelData` delegatu to tutaj **ten sam obiekt** co element modelu (zmierzone:
  `modelData === networks[0]` daje `true`), więc zaznaczenie wiersza można trzymać
  przez porównanie tożsamości. To NIE jest sprzeczne z pułapką z historii powiadomień
  — tam model był tablicą zwykłych obiektów JS i delegat dostawał kopię; tu elementy
  są QObject-ami i przechodzą jako wskaźniki.
- Wybrane urządzenie potrafi zniknąć z BlueZ (znalezione przy skanowaniu przepada
  kilka sekund po jego końcu). Panel pilnuje tego przez `Connections` na
  `Bluetooth.devices` i czyści wybór, inaczej formularz pokazywałby dane
  urządzenia, którego już nie ma.

### Wybór monitora

Quickshell nie zna pojęcia „monitora głównego" (Wayland go nie ma), a kolejność
`Quickshell.screens` **nie** odpowiada priorytetom kompozytora — na desktopie z KDE
`screens[0]` to drugi monitor. Monitor można wskazać po nazwie w `config.jsonc`
(`general.screen`); **domyślnie jest pusto**, czyli automat: ekran w punkcie `(0,0)`,
a potem pierwszy z listy. Nie wpisuj nazwy w `config.default.jsonc` — projekt chodzi
na dwóch maszynach o różnych monitorach (`DP-1` na desktopie, `eDP-1` na laptopie).

### DockLink (dock PluDE)

Dock i launcher z `~/PluDE` chodzą jako **osobny** proces (inaczej każda edycja
docka przeładowywałaby wyspę: nowe `AUTHORIZE` Discorda, restart mostków).
`DockLink.qml` zbiera stan dla docka i pisze go do
`$XDG_RUNTIME_DIR/plude/island.json` przy zmianie (150 ms zwłoki) i co 5 s.
Po tym dock poznaje, że wyspa żyje. Zawartość: czasy powiadomień z historii
per id `.desktop` (bez transferów), postęp transferów per aplikacja, stan
rozmowy Discorda i `hidden` (ukrycie skrótem, `Binding` w `shell.qml`).

W drugą stronę: `ipc call island showNotifications <id>` (klik w plakietkę)
emituje `DockLink.showNotificationsRequested`. Obsługuje go `Connections`
w delegacie `Variants` w `shell.qml`, nie `DynamicIsland.qml`. Tą samą drogą
pasek PluDE otwiera nakładki: `ipc call island toggleOverlay wifi|bluetooth`
(`DockLink.overlayRequested`; ta sama nakładka drugi raz ją zamyka).

Okno na pełnym ekranie chowa wyspę na jej monitorze: `shell.qml` →
`fullscreenOn()`, tą samą drogą co `hiddenByUser` (zamyka też nakładkę, bo
schowane okno z `Exclusive` zjadałoby klawisze). Idzie przez `ToplevelManager`,
więc na KWinie (pusta lista) po prostu nigdy nie zachodzi.

## Styl

**Język.** Kod i komentarze po polsku. Nazwy właściwości i id-ków po angielsku,
zgodnie z konwencją QML. Komunikaty dla użytkownika (`console.warn`) po polsku.

**Komentarze tłumaczą „dlaczego", nie „co".** Kod jest czytelny sam z siebie;
komentarze istnieją po to, żeby utrwalić pułapkę, która kiedyś kosztowała debugowanie.
Jeśli coś wygląda na nadmiarowe lub dziwne, komentarz ma wyjaśniać, dlaczego prostsza
wersja nie działa. Nie komentuj rzeczy oczywistych.

**Ustawienia jako nazwane właściwości na górze pliku**, z komentarzem wyjaśniającym
zakres i skutek — nie wartości wpisane w środku kodu. Te, które ma zmieniać
użytkownik, biorą wartość z `IslandConfig` (patrz wyżej). Przykłady: `collapseDelay`,
`noticeDuration`, `spectrumSmoothingMs`, `noiseReduction`. Gdy dobierasz liczbę
doświadczalnie, zapisz pomiar w README, żeby następny nie zgadywał od zera.

**Formatowanie.** Cztery spacje na poziom, brak tabów. Sekcje najwyższego poziomu
oddzielone blokiem trzech linii (linia myślników, opis, linia myślników), sekcje
wewnątrz komponentu jednolinijkowym `// ---- opis ----`.

**Wartości wyprowadzaj, nie powielaj.** `readonly property` z wyrażeniem zamiast
ręcznie synchronizowanych stanów.

### Rzeczy, których świadomie tu nie ma

- `qmldir` — psuje niejawny import komponentów z katalogu.
- Cień pod wyspą — `MultiEffect` wymaga paddingu warstwy, pominięte celowo.
- `DesktopEntries` / ikona aplikacji — w pigułce ma być okładka utworu, nie logo
  przeglądarki. To była wyraźna decyzja użytkownika.

### Pułapki geometryczne

Dodatki do rozmiarów muszą być **parzyste**, gdy element bazowy ma parzysty rozmiar.
Pierścień hovera z `parent.width + 9` na przycisku 30 px dawał idealny środek na
−4,5 px, a `anchors.centerIn` zaokrągla — pierścień siadał pół piksela za wysoko
i odstęp na dole był węższy. Przy zmianie rozmiarów przycisków sprawdź to ponownie.

Wewnątrz positionera (`Row`, `Column`) nie używaj `anchors` do osi prostopadłej —
ustaw `y` ręcznie. Positioner steruje tylko jedną osią i kotwice potrafią się z nim gryźć.

`clip: true` na `Rectangle` z `radius` **nie** zaokrągla przycinania — jest prostokątne.
Do zaokrąglonego przycinania używaj `IslandClip` (projektowy), **nie**
`ClippingRectangle` z `Quickshell.Widgets`. Ten drugi zbiera zawartość
w `ShaderEffectSource` z wygładzaniem, a przy ułamkowym skalowaniu (DP-1: 1,7)
tekstura nie leży 1:1 na pikselach i filtr liniowy rozmywa czcionkę. `IslandClip`
używa tego samego shadera Quickshella, ale przez `layer` z `smooth: false`.
Ostrość mierzy się zrzutem `spectacle -b -n -m -o x.png` (natywna rozdzielczość
monitora pod kursorem; `-f` składa ekrany w skali 2 i sam rozmywa).
