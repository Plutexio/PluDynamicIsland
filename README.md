# PluDynamicIsland

Dynamiczna wyspa w stylu iOS dla [Quickshell](https://quickshell.org) (Wayland, layer-shell).

## Uruchomienie

```sh
qs -p ~/PluDynamicIslandQuickshell
```

Na stałe (wtedy wystarczy samo `qs`):

```sh
mkdir -p ~/.config/quickshell
ln -s ~/PluDynamicIslandQuickshell ~/.config/quickshell/island
qs -c island
```

Logi: `qs -p . --log-times > IslandLogs.log 2>&1`

### Ukrywanie skrótem klawiszowym

Wyspa wystawia przez IPC cel `island` z funkcjami `toggle`, `hide`, `show`
i `isHidden`:

```sh
qs -p ~/PluDynamicIslandQuickshell ipc call island toggle
```

Na **Hyprlandzie** jest też skrót globalny (`hyprland-global-shortcuts-v1`).
Protokół nie przypisuje klawisza — robi to konfiguracja kompozytora, a wyspa
zgłasza tylko nazwę. W `~/.config/hypr/hyprland.conf`:

```
bind = SUPER, I, global, quickshell:islandToggle
```

Sprawdzenie, czy skrót się zarejestrował: `hyprctl globalshortcuts`.

Na **KDE** protokołu nie ma, więc skrót ustawia się ręcznie: **Ustawienia
systemowe → Klawiatura → Skróty → Dodaj nowy → Polecenie lub skrypt**, wklej
polecenie wyżej (z pełną ścieżką zamiast `~`) i przypisz klawisz. Schowana wyspa zdejmuje całe okno, więc nie łapie kursora,
a stan przeżywa przeładowanie plików na żywo (`PersistentProperties`).
Powiadomienia i tak trafiają do historii, tylko nie widać dymka.

## Jak to działa

- **W spoczynku** — mała pigułka z miniaturką okładki tego, co gra, zegarem
  i wizualizacją spektrum dźwięku. Miniaturka pojawia się dopiero, gdy okładka
  faktycznie się wczyta — inaczej siedziałby tam pusty kwadracik.
- **Po najechaniu** — rozwija się w pionową karuzelę pięciu kart
  przewijaną kółkiem myszy (w dół = następna): **muzyka** (okładka, tytuł, wykonawca, pasek
  postępu, przyciski, pigułka z wyjściem dźwięku — klik przełącza na następny
  sink PipeWire), **Discord** (kanał, timer, mute / deafen / rozłącz),
  **zegar** (duży zegar + data), **łączność** (przełączniki Wi‑Fi i Bluetooth,
  lista urządzeń Bluetooth z baterią) i **powiadomienia** (świeże powiadomienie
  na całej karcie jak dymek, trwający transfer plików, historia z przyciskiem
  otwarcia aplikacji przy każdym wpisie). Kropki pionowo przy
  prawej krawędzi pokazują aktywną kartę.
- **Przy nowym powiadomieniu** — rozwija się sama na ~4,5 s na karcie
  powiadomień, potem wraca na kartę, na której była. Świeże powiadomienie
  zajmuje całą kartę, niższą niż historia (`popupHeight` 118 px zamiast
  `historyHeight` 170 px): ikona, tytuł, do dwóch linii treści, akcje. Znika
  z niej po wygaśnięciu (`popupDuration`, 5 s) albo po kliknięciu — wtedy
  karta pokazuje historię. Najechanie wstrzymuje zwijanie i wygaszanie,
  żeby dało się kliknąć akcję.
- **Przy starcie transferu plików** (kopiowanie w Dolphinie, pobieranie) —
  rozwija się na ~3 s ze szczegółami, a potem przez cały transfer pod wyspą
  wisi cienki pasek postępu, z małą przerwą od krawędzi.
- **Przy zmianie utworu lub play/pauzie** — rozwija się sama na ~3 s na karcie
  muzyki, jak powiadomienie w iOS.
- **Podczas rozmowy na Discordzie** — obok zwiniętej pigułki stoi druga, mała:
  zielona kropka, nazwa kanału (w rozmowie prywatnej — rozmówcy) i ikona
  wyciszenia, co 4 s (`pills.voiceSwapMs`) na zmianę z czasem rozmowy —
  przewijanym jak na bębnie. Po godzinie czas to `HH:MM:SS`, a bez animacji
  w pętli (`loopAnimations`) `HH:MM`. Najechanie na nią rozwija wyspę od
  razu na karcie Discorda.
- **Podczas udostępniania ekranu** — po lewej od zwiniętej pigułki stoi
  informacyjna pigułka z czerwoną kropką, nazwą aplikacji, która
  odbiera ekran, i timerem. Nie reaguje na kursor.
- **Zerknięcia** — zwinięta pigułka rośnie na chwilę i pokazuje krótki
  komunikat, bez rozwijania: głośność, jasność, Caps Lock, ładowarka, start
  nagrywania z mikrofonu / kamery, koniec długiej komendy w terminalu,
  dowolny skrypt przez IPC. Patrz [Zerknięcia](#zerknięcia).
- **Gdy odlicza minutnik KClock** — po lewej od pigułki (za pigułką
  udostępniania) stoi pigułka z odliczaniem; gdy zadzwoni, wyspa rozwija się
  na karcie zegara z przyciskiem wyciszenia. Patrz
  [Minutniki KClock](#minutniki-kclock).
- **Gdy coś nagrywa** — kropka przy prawej krawędzi zwiniętej pigułki, jak
  w iOS: pomarańczowa = mikrofon, zielona = kamera. Patrz
  [Prywatność](#prywatność-mikrofon-kamera-ekran).

### Karty

Wyspa pamięta ostatnio używaną kartę. Dopóki nie przewiniesz ręcznie, karta
startowa podąża za odtwarzaczem: muzyka, gdy coś gra, inaczej zegar. Po
zakończeniu rozmowy karta Discorda oddaje miejsce muzyce (lub zegarowi).

Karta AirPodsów istnieje tylko przy połączonych słuchawkach i stoi na lewo od
muzyki, więc indeksy wszystkich kart przesuwają się wtedy o jeden. Dlatego wyspa pamięta
aktywną kartę po **nazwie** (`currentKey`, lista `cardKeys`), a indeks
`currentCard` jest z niej wyprowadzony — przy indeksie trzymanym wprost
połączenie słuchawek przełączałoby kartę pod ręką (muzyka → AirPodsy).

Podczas rozmowy, gdy obok siebie stoją dwie pigułki, każda otwiera swoją kartę:
główna muzykę (zegar, gdy nic nie gra), pigułka rozmowy Discorda. Pamięć
ostatniej karty działa wtedy tylko przy przewijaniu kółkiem.

Timer rozmowy liczy `SystemClock`, nie `Timer` — `Timer` z interwałem 1000 ms
dryfuje i co jakiś czas dwa odczyty wypadały po obu stronach granicy sekundy,
przez co licznik skakał o 2. `SystemClock` tyka równo z sekundą zegara
(zmierzone: stale ~6 ms po pełnej sekundzie).

Każda karta ma własny rozmiar docelowy (`cardWidths` / `cardHeights`), a wyspa
animuje się do rozmiaru aktywnej. Karty leżą jedna pod drugą jak lista: każda
w slocie o swojej wysokości, z odstępem `cardGap` (24 px), a zawartość ma stały
rozmiar i jest wyśrodkowana w slocie, więc przy animacji nic się nie przelicza —
sąsiednie karty są po prostu nad i pod wyspą. Odstęp dobrany tak, żeby przekraczał
przestrzelenie sprężyny (~3% wysokości, czyli ~5 px przy najwyższej karcie 170 px):
przy 24 px zrzuty wszystkich kart w spoczynku nie pokazują brzegu sąsiada.
Kropki stron stoją pionowo przy prawej krawędzi.

**Przejazd karuzeli animuje się tylko wtedy, gdy kartę zmieniasz kółkiem.**
Kartę ustawioną przez samą wyspę — powiadomienie, start transferu, zmiana
utworu, najechanie na pigułkę rozmowy, powrót po auto-rozwinięciu — dostajesz
od razu na miejscu: wyspa rozwija się wtedy jednocześnie z przejazdem kart
i widać przewijanie, którego nikt nie zamawiał. Decyduje `animateCardChange`,
ustawiane przez `setCard(karta, animowane)` **przed** zmianą karty; flaga
zostaje do następnej zmiany, bo `Behavior` sprawdza `enabled` dopiero w chwili,
gdy powiązanie `stripOffset` przeliczy się na nową wartość — nie ma czego
zerować po animacji. Zmierzone: automatyczna zmiana to jeden skok `stripOffset`
(0 → 1760, bez klatek pośrednich), ręczna jedzie 440 px w ~420 ms.

Kółko: jeden ząbek (`wheelStepDelta` = 120 jednostek `angleDelta`) to jedna
karta; touchpad sumuje drobne porcje. Po przeskoku kolejne zdarzenia są
ignorowane przez `wheelCooldownMs`, inaczej bezwładność touchpada przeskakiwałaby
dwie karty naraz. Kółko w dół i przesunięcie w prawo idą do następnej karty.

Wyspa nie rezerwuje miejsca na ekranie (`ExclusionMode.Ignore`), a dzięki
masce wejściowej (`mask: Region`) łapie myszkę **wyłącznie na swoim kształcie** —
reszta paska przepuszcza kliknięcia do okien pod spodem.

### Dlaczego maska i hover mają osobny rozmiar (`reachWidth`/`reachHeight`)

Maska wejściowa i obszar reagujący na kursor **nie** idą za animowaną szerokością
wyspy, tylko od razu skaczą do rozmiaru docelowego. Gdyby szły za animacją
(520 ms), kursor jadący do skrajnego przycisku wyprzedziłby rozwijającą się
wyspę, wypadł poza region wejściowy okna, kompozytor wysłałby „pointer leave"
i wyspa zwinęłaby się w trakcie sięgania po przycisk.

Hover siedzi w osobnym `Item` (`hoverArea`) z `HoverHandler`, **pod** wyspą.

Położenie pod spodem jest istotne. Qt dostarcza hover **tylko najwyższemu
elementowi, który go przyjmuje** — i nie zmienia tego `blocking: false` na
`HoverHandler`, wbrew temu, co sugeruje nazwa tej właściwości. Gdy podkładka
leżała na wierzchu, przyciski nie dostawały hovera w ogóle (klikanie działało,
bo goły `Item` nie przyjmuje klawiszy myszy — stąd mylące wrażenie, że wszystko
jest w porządku).

Dlatego stan kursora składa się z **trzech** źródeł:

```qml
readonly property bool pointerInside: areaHover.hovered || controlsHovered || pillHover.hovered
```

Przycisk pod kursorem przejmuje hover na wyłączność i podkładka przestaje go
widzieć — bez zsumowania źródeł wyspa zwijałaby się w chwili najechania
na przycisk. Trzecie źródło to podkładka pigułki rozmowy (`pillHoverArea`),
która żyje przez **całą** rozmowę, także gdy wyspa jest rozwinięta i pigułka
schowana: prawy koniec pigułki wystaje poza zasięg rozwiniętej wyspy, więc gdyby
podkładka znikała razem z pigułką, kursor na jej końcu wypadałby poza maskę,
wyspa by się zwijała, pigułka wracała pod kursor i tak w kółko.

## Pliki

| Plik | Rola |
| --- | --- |
| `shell.qml` | Punkt wejścia; wybór monitora (`general.screen` z konfiguracji). |
| `DynamicIsland.qml` | Samo okno wyspy: stan, animacje, oba widoki. |
| `IslandButton.qml` | Okrągły przycisk sterowania (hover: pierścień + powiększenie). |
| `IslandIcon.qml` | Ikony (play/pause/next/prev, mikrofon, słuchawki, rozłącz, logo Discorda) rysowane wektorowo (`QtQuick.Shapes`). |
| `CavaService.qml` | Singleton: spektrum dźwięku z [cavy](https://github.com/karlstav/cava). |
| `SpectrumBars.qml` | Słupki widma — jeden komponent dla zwiniętej pigułki i wizualizatora na karcie muzyki. |
| `EqualizerService.qml` | Singleton: 10-pasmowy korektor z lsp-plugins wpięty w PipeWire (smart filter), gotowe i własne ustawienia. |
| `EqualizerPanel.qml` | Panel korektora na całą wyspę: przełącznik, ustawienia, suwaki pasm z krzywą. |
| `MixerPanel.qml` | Mikser na całą wyspę: głośność wyjścia i po wierszu na aplikację (dane w `AudioService`). |
| `MixerRow.qml` | Wiersz miksera: ikona wyciszająca, nazwa, procent, suwak. |
| `DiscordService.qml` | Singleton: stan rozmowy głosowej i komendy mute/deafen/rozłącz przez mostek. |
| `PrivacyService.qml` | Singleton: co nagrywa — ekran i mikrofon z `pw-dump -m` (PipeWire), kamera z `camera_watch.py`. |
| `camera_watch.py` | Kto trzyma otwarte `/dev/video*` (inotify + `/proc`) — kamera używana z pominięciem PipeWire. |
| `GlanceService.qml` | Singleton: kolejka zerknięć w zwiniętej pigułce (priorytety, czasy, IPC). |
| `HudService.qml` + `hud_bridge.py` | Jasność ekranu (PowerDevil albo `/sys/class/backlight`) i Caps Lock (dioda klawiatury). |
| `TimerService.qml` + `kclock_bridge.py` | Minutniki KClock (`kclockd` po D-Bus): stan, start/pauza, reset, wyciszenie. |
| `ClockCard.qml` | Karta zegara: zegar z datą i lista minutników KClock. |
| `integrations/island.zsh` | Hook zsh: zerknięcie po długiej komendzie. |
| `ConnectivityCard.qml` | Karta łączności: przełączniki Wi‑Fi / Bluetooth, lista urządzeń Bluetooth. |
| `NotificationService.qml` | Singleton: serwer powiadomień (Quickshell) + mostek transferów KDE, historia. |
| `NotificationCard.qml` | Karta powiadomień: dymek na całej karcie / trwający transfer nad historią. |
| `AudioService.qml` | Singleton: sinki PipeWire i przełączanie domyślnego wyjścia. |
| `AudioOutputChip.qml` | Pigułka na karcie muzyki: bieżące wyjście **i** głośność (wypełnienie + procent). |
| `kde_jobs_bridge.py` | Serwer `org.kde.JobViewServer` w Pythonie — postęp kopiowania i pobierania z KDE. |
| `window_activator.py` | Podnosi okno aplikacji przez D-Bus KWina — **tylko na KDE**; na Hyprlandzie robi to `ToplevelManager` w QML. |
| `WifiPanel.qml` | Nakładka Wi‑Fi: lista sieci + formularz (hasło, sieć ukryta, 802.1X). |
| `BluetoothPanel.qml` | Nakładka Bluetooth: lista urządzeń, parowanie, pytania agenta (PIN, klucz, potwierdzenie). |
| `NetworkService.qml` | Singleton: sieci Wi‑Fi, skaner, łączenie (znane przez Quickshell, nowe przez `nm_connect.py`). |
| `BluetoothService.qml` | Singleton: adapter + `rfkill`, mapowanie ikon i agent parowania przez mostek. |
| `bt_agent_bridge.py` | Agent parowania BlueZ (`org.bluez.Agent1`) — bez niego `pair()` nie ma kogo zapytać o PIN. |
| `nm_connect.py` | Zakłada i uruchamia połączenie Wi‑Fi przez D-Bus NetworkManagera; sekrety idą **stdin**, nie `argv`. |
| `IslandTextField.qml` | Pole tekstowe formularza (maskowanie hasła, podgląd okiem, filtr cyfr). |
| `IslandDropdown.qml` | Lista wyboru (zabezpieczenia, metoda EAP); stanu sama nie zmienia. |
| `IslandCheckbox.qml` | Pole wyboru z podpisem. |
| `IslandTextButton.qml` | Przycisk z napisem („Połącz", „Sparuj") z wariantem `busy`. |
| `IslandConfig.qml` | Singleton: konfiguracja użytkownika z `config.jsonc` (parser JSONC, walidacja, przeładowanie na żywo). |
| `config.default.jsonc` | Domyślne wartości i opis wszystkich opcji; szablon kopii w `~/.config`. |
| `HyprlandShortcut.qml` | Skrót globalny Hyprlanda, ładowany Loaderem tylko tam, gdzie protokół istnieje. |
| `AirPodsService.qml` | Singleton: bateria, czujnik ucha i tryb redukcji hałasu AirPodsów przez mostek. |
| `AirPodsCard.qml` | Karta AirPodsów: baterie L / P / etui i przełącznik trybu hałasu. |
| `airpods_bridge.py` | Mostek Python ↔ AirPodsy (protokół AAP po L2CAP), pilnuje połączenia przez D-Bus BlueZ. |
| `IslandSwitch.qml` | Przełącznik w stylu iOS (tor + gałka), zgłasza `toggled`, stanu sam nie zmienia. |
| `discord_bridge.py` | Mostek Python ↔ lokalne RPC Discorda (gniazdo unixowe), JSON linia po linii. |
| `UpdateService.qml` | Singleton: przy starcie `git fetch`, nowe commity na `master` → pytanie, fast-forward po „Tak". |
| `UpdatePanel.qml` | Pytanie o aktualizację na całą wyspę: lista commitów, Tak / Nie, wynik. |
| `CardSlot.qml` | Slot pionowej karuzeli kart (wysokość karty) z głębią przy przewijaniu (skala + przygaszenie od odległości). |
| `CascadeShift.qml` | Wejście kaskadowe bloków karty — `Translate` z opóźnieniem zależnym od kroku. |
| `ArtSwap.qml` | Okładka z przejściem przy zmianie utworu: obrót wokół osi Y albo przenikanie. |
| `RollingText.qml` | Tekst, który przy zmianie wjeżdża od dołu (tytuł, wykonawca). |
| `RollingDigits.qml` | Zegar jak licznik: przewija się tylko zmieniona cyfra. |
| `LiquidPill.qml` | Pigułka obok wyspy, która wypływa z niej jak kropla (szyjka między nimi). |
| `EventRipple.qml` | Fala wokół wyspy przy zdarzeniu (powiadomienie, AirPodsy, minutnik, ładowarka, kanał). |

## Wybór monitora

W `config.jsonc`: `"general": { "screen": "DP-1" }` (domyślnie `""` = wybór automatyczny).

Quickshell nie zna pojęcia „monitora głównego" — Wayland go nie ma — a kolejność
`Quickshell.screens` **nie** odpowiada priorytetom kompozytora (na desktopie z KDE
`screens[0]` to HDMI-A-1, czyli ten drugi). Dlatego monitor można wskazać po nazwie.
Nazwy wypiszą:

```sh
hyprctl monitors      # Hyprland
kscreen-doctor -o     # KDE
```

Jak podanej nazwy nie ma (monitor odłączony, zmiana nazwy), wyspa spada na ten
w punkcie `(0,0)`, a w ostateczności na pierwszy z listy — nie znika.

## Ustawienia

Wszystko, co da się sensownie zmieniać bez grzebania w kodzie, siedzi w
**`~/.config/PluDynamicIsland/config.jsonc`** — poza projektem, więc zmiany
nie ruszają plików w gicie, a laptop i desktop mają własne wartości.

- Najwygodniej: **Ustawienia PluDE → Wyspa** (`~/PluDE`). Strona zmienia
  pojedyncze wartości w pliku i zostawia Twoje komentarze.
- Plik tworzy się sam przy pierwszym starcie jako kopia
  [`config.default.jsonc`](config.default.jsonc) — z opisem każdej opcji.
- Zmiany działają **od razu po zapisie**, bez restartu wyspy.
- Komentarze `//` i `/* */` oraz przecinek po ostatnim elemencie są dozwolone.
- Brakujący klucz = wartość domyślna, więc wystarczy zostawić to, co zmieniasz:

  ```jsonc
  {
      "cards": { "hidden": ["discord"] },
      "clock": { "pillFormat": "h:mm AP" },
      "spectrum": { "bars": 8, "colorFromArt": false }
  }
  ```

- Błąd składni → `WARN [config] …config.jsonc:12:5: brak przecinka po "bars"`
  i wyspa zostaje przy poprzedniej działającej konfiguracji. Nieznany klucz,
  zły typ, wartość spoza zakresu albo zły kolor → ostrzeżenie i wartość
  domyślna tylko dla tego jednego klucza.
- Nowe opcje z aktualizacji projektu **nie dopisują się** do istniejącej kopii
  (działają z wartością domyślną). Pełna lista jest zawsze w
  `config.default.jsonc`; usunięcie kopii każe wyspie zapisać świeżą.

Sekcje: `general` (monitor, język, odstęp od góry, animacje w pętli), `cards`
(ukrywanie kart), `expand` (auto-rozwinięcia: czy i na ile), `clock` (formaty),
`spectrum` (słupki, fps, wygładzanie, kolor z okładki), `battery` (obwódka,
kolory, puls, poszerzenie przy ładowarce), `volume`, `equalizer` (zapas na
podbicia), `glances` (koniec komendy, IPC, jasność, Caps / Num Lock), `privacy` (kropka
i zerknięcie przy nagrywaniu), `pills` (pigułki rozmowy i udostępniania), `notifications`,
`bluetooth`, `wifi`, `updates` (sprawdzanie aktualizacji przy starcie).

Poza plikiem zostały: sekrety Discorda (`discord.json`), przełącznik pauzy
AirPodsów (`airpods.json`, zmienia go karta — plik z komentarzami nie dałby się
nadpisać z wyspy bez ich utraty), stan korektora (`equalizer.json`, z tego
samego powodu), pominięty commit aktualizacji (`update.json`) i geometria (rozmiary kart, slotów i nakładek,
na górze `DynamicIsland.qml`), bo jej zmiana wymaga przeliczenia reszty układu.

### Animacje w pętli (`general.loopAnimations`)

`"auto"` = tak na desktopie, nie na laptopie (bateria z UPower); `"on"` / `"off"`
wymusza. Dotyczy pulsu obwódki przy ładowaniu i kropek (rozmowa, udostępnianie,
awaryjna kropka muzyki); wyłączone świecą stałym kolorem. Każda klatka takiej
animacji to przerysowanie całego ekranu w kompozytorze. Zmierzone na laptopie
(Intel UHD 630, 4K, Hyprland z rozmyciem): puls obwódki trzymał GPU na 74%
zajętości, bez niego 11%. Z tego samego powodu `spectrum.framerate` = 0 daje
60 fps na desktopie i 30 na laptopie.

### Efekty (`effects`)

Osiem przełączników, każdy efekt osobno. Wszystkie są **jednorazowe** — grają
przy zdarzeniu i stają, więc nie podlegają `loopAnimations` i w spoczynku nic
nie kosztują:

| Klucz | Co robi |
| --- | --- |
| `glassEdge` | Ramka wyspy z gradientem (jasna u góry), na karcie muzyki dół łapie kolor widma. |
| `artGlow` | Rozmyta okładka pod kartą muzyki + poświata w kolorze widma od dołu. |
| `ripple` | Fala wokół wyspy: powiadomienie i AirPodsy (biała), minutnik (pomarańczowa), ładowarka (zielona), wejście na kanał (fioletowa). |
| `liquidPills` | Pigułki rozmowy / udostępniania / minutnika wypływają spod wyspy jak kropla. |
| `carouselDepth` | Przewijane kółkiem karty maleją do 90% i przygasają do 35% na odległość slotu. |
| `cascade` | Bloki karty (okładka, tekst, przyciski) wpływają po kolei, co 55 ms. |
| `trackChange` | Okładka obraca się wokół osi Y, tytuł i wykonawca wjeżdżają od dołu; okładka w poświacie przenika. |
| `rollingClock` | Cyfry zegara (pigułka i karta zegara) przewijają się jak w liczniku. |

Liczby dobrane zrzutami (`grabToImage` w kopii projektu, animacje spowolnione
do 8 s, żeby złapać stany pośrednie): poświata `artGlowOpacity` 0,42 i
`artGlowTint` 0,22 zostawiają czytelny szary tekst wykonawcy także na jasnej
okładce. Kropla: pigułka odjeżdża do odstępu `stretchGap` = max(16, 2,2 ×
`pills.gap`) (≈ 18 px), szyjka pęka 2 px wcześniej, potem pigułka wraca na
miejsce sprężyście (`OutElastic`, 700 ms). Przy pierwszej wersji szyjka pękała
przy ~7 px, czyli przed spoczynkiem, i żyła ułamek sekundy — na zrzutach
spowolnionych ×8 było ją widać w jednej klatce na kilkanaście; teraz w kilku,
przez ~200 ms. Przewężenie rośnie z potęgą 1,8 odstępu, więc szyjka długo
trzyma grubość.

### Geometria (w kodzie)

Na górze `DynamicIsland.qml`:

| Właściwość | Domyślnie | Znaczenie |
| --- | --- | --- |
| `jobBarGap` | `4` | Przerwa między wyspą a paskiem postępu pod nią (px). |
| `wheelStepDelta` | `120` | Ile `angleDelta` kółka na jedną kartę (120 = jeden ząbek). |
| `overlayWidth` | `620` | Szerokość nakładek Wi‑Fi / Bluetooth (px). |
| `overlayHeight` | `360` | Wysokość nakładek (px); wchodzi do wysokości okna zawsze, także przy zamkniętej nakładce. |
| `eqWidth` × `eqHeight` | `440` × `250` | Wyspa z otwartym korektorem; szerokość nie mniejsza niż karta muzyki. |

Rozmiary wyspy: `collapsedWidth/Height` oraz `cardWidths/cardHeights` per karta
(`expandedWidth/Height` wynikają z aktywnej karty **albo z otwartej nakładki**).
Nakładki nie są kartami karuzeli — zastępują cały pasek kart, więc kółko
nad formularzem nie przewinie karty spod ręki.

Zmierzone przy otwartej nakładce: `expandedWidth/Height` = 620 × 360,
`reachWidth/Height` = to samo (maska okna zgadza się z kształtem), wysokość
całego okna = 381 px, `cardStrip.opacity` = 0.

## Discord

Karta Discorda i pigułka rozmowy biorą stan z lokalnego RPC Discorda (to samo
gniazdo, którego używają gry do „Rich Presence"). Działa z natywnym klientem;
ścieżki dla Flatpaka i Snapa też są sprawdzane.

### Konfiguracja (jednorazowo)

1. [discord.com/developers](https://discord.com/developers/applications) →
   *New Application* → skopiuj **Client ID**.
2. Zakładka *OAuth2* → *Redirects* → dodaj `http://localhost` → skopiuj
   **Client Secret**.
3. Zapisz `~/.config/PluDynamicIsland/discord.json` (uprawnienia `0600`):

   ```json
   {"client_id": "...", "client_secret": "..."}
   ```

4. Przy pierwszym połączeniu Discord pokaże **okno zgody** — kliknij
   *Authorize*. Token ląduje w `~/.config/PluDynamicIsland/discord_token`
   i jest używany przy kolejnych startach. Gdy wygaśnie, mostek kasuje go
   i prosi o zgodę jeszcze raz.

Plik z sekretami leży celowo poza katalogiem projektu, żeby nie wyciekł przy
kopiowaniu repozytorium. Bez niego karta pokazuje „Brak konfiguracji", reszta
wyspy działa normalnie.

### Dlaczego mostek w Pythonie

Discord rozmawia ramkami binarnymi `[op u32le][len u32le][json]`, a
`Quickshell.Io.Socket` pisze i czyta wyłącznie tekst (`write(QString)` +
`SplitParser`) — bajty nagłówka ≥ 0x80 i NUL przeszłyby przez UTF‑8 i się
rozjechały. `discord_bridge.py` tłumaczy ramki na JSON linia po linii przez
stdin/stdout, a `DiscordService.qml` trzyma go jako `Process`, tak samo jak
cavę.

Rzeczy, na które trzeba uważać:

- Mostek **nigdy nie kończy się sam** po rozłączeniu z Discordem — czeka i łączy
  się ponownie co 5 s. Jedyny celowy koniec to kod `3` (brak pliku konfiguracji),
  po którym serwis go nie restartuje.
- Endpoint `POST /oauth2/token/rpc` (`rpc_token`, omijający okno zgody) zwraca
  dziś `404` — Discord go wycofał. Kod nadal próbuje, ale realnie liczy się
  ścieżka z oknem zgody.
- Cloudflare przed API Discorda odrzuca domyślny User-Agent `urllib`
  kodem `403` (error 1010). Mostek wysyła własny.
- Discord unieważnia `code` z `AUTHORIZE`, gdy wymiana na token się ociąga, więc
  żądanie HTTP idzie od razu po odebraniu ramki, zanim mostek wróci do `select`.
- Stan początkowy mute/deafen bierze się z `GET_VOICE_SETTINGS` zaraz po
  uwierzytelnieniu — bez tego przyciski pokazywałyby „niewyciszony" aż do
  pierwszej zmiany.

Ręczny test mostka (bez wyspy):

```sh
python3 discord_bridge.py                          # wypisuje stan i logi JSON-em
echo '{"cmd":"mute","value":true}' | python3 discord_bridge.py
```

## Prywatność: mikrofon, kamera, ekran

`PrivacyService` mówi, co w tej chwili nagrywa. Mikrofon i kamera dają kropkę
w zwiniętej pigułce (pomarańczowa / zielona, kamera wygrywa) i na starcie
zerknięcie z nazwą aplikacji; ekran ma swoją pigułkę po lewej.

**Mikrofon** to aktywny *link* w PipeWire ze źródła (`Audio/Source*`) do
strumienia aplikacji w stanie `running`. Po samej klasie strumienia się nie da:
cava też jest `Stream/Input/Audio`, tylko podpiętym do `Audio/Sink`, czyli do
monitora wyjścia (zmierzone — to samo dotyczy każdego wizualizatora).
Pomijane są strumienie z `stream.monitor` (pomiar poziomu w mikserze) i
aplikacje z `privacy.ignoredApps` — np. easyeffects trzyma mikrofon stale,
żeby go filtrować, a wtedy kropka świeciłaby bez przerwy. Chromium (Brave,
Discord) podpisuje strumień nazwą silnika (`WEBRTC VoiceEngine`), więc wtedy
nazwa idzie z `application.process.binary`.

**Kamera** z PipeWire jest prawie niewidoczna: Brave, Chrome i Discord
(Electron) domyślnie otwierają `/dev/video*` wprost. `camera_watch.py` trzyma
inotify na urządzeniach (`IN_OPEN` / `IN_CLOSE` działają też na plikach
urządzeń — zmierzone) i dopiero po zdarzeniu przegląda `/proc/*/fd`, więc bez
odpytywania. Jedno otwarcie pociąga kilka krótkich otwarć przez inne procesy
(zmierzone: 4 pary), stąd 300 ms na uspokojenie. Gdy urządzenie trzyma sam
`pipewire`, nazwa aplikacji idzie z linku `Video/Source (v4l2) → strumień`.
Kamera przez PipeWire nie jest już też brana za udostępnianie ekranu.

**Ekran**: na Waylandzie każde przechwytywanie (Discord, OBS, przeglądarka) to
strumień wideo z kompozytora do aplikacji przez PipeWire. Szukamy węzła
`Stream/Input/Video` w stanie `running`, który nie idzie z kamery i którego
odbiorcą nie jest pulpit (`ignoredScreenApps`, domyślnie `plasmashell` —
konsumuje `kwin_wayland` na potrzeby miniatur okien i istnieje zawsze,
w stanie `suspended`).

Przez 3 s od startu serwis nie zgłasza początku nagrywania: instancja
przeładowuje się na żywo i trwająca rozmowa dawałaby zerknięcie przy każdej
edycji pliku.

Zamiast odpytywać `pw-dump` co kilka sekund, serwis trzyma `pw-dump -m`
(tryb monitora): pierwszy zrzut to wszystkie obiekty, potem przychodzi tablica
z każdą zmianą. Aktualizacja węzła zawiera pełny stan i właściwości (nie deltę),
a usunięty obiekt to `{"id": N, "info": null}`. Tablice są wieloliniowe —
granicą jest samotny `]` na początku linii, wszystko w środku jest wcięte.

Jeśli udostępnianie nie jest wykrywane, sprawdź w trakcie sharowania, jak
nazywa się odbiorca i w jakim jest stanie:

```sh
pw-dump | grep -B2 -A30 '"Stream/Input/Video"' | grep -E 'application.name|node.name|"state"'
```

Timer udostępniania, jak timer rozmowy, liczy `SystemClock`, nie `Timer`.

## Minutniki KClock

Wyspa nie ma własnych minutników — pokazuje i steruje tymi z **KClock**
(`kclockd`), więc minutnik nastawiony w aplikacji odlicza na wyspie, a
zatrzymany na wyspie stoi też w aplikacji. `kclock_bridge.py` rozmawia
z `kclockd` po D-Bus (Quickshell nie ma klienta D-Bus w QML).

- **Karta zegara** (`ClockCard.qml`) przy minutnikach rośnie do 440 px i
  pokazuje je obok zegara: czas, nazwa (albo długość — KClock nazywa każdy
  nowy minutnik „Timer”), pasek postępu, start/pauza, reset, a przy
  dzwoniącym — wyciszenie. Więcej niż trzy = lista przewijana kółkiem.
- **Nowy minutnik**: plusik w lewym górnym rogu karty otwiera wybierak —
  czas kółkiem (±1 min, z Shiftem ±5; obrót sumowany do pełnego ząbka jak
  przy głośności), strzałkami albo presetem 1/5/10/25 min, i pomarańczowy
  start. Minutnik powstaje w KClock (`addTimer`) i od razu odlicza; zostaje
  na liście jak każdy inny. Klik w zegar otwiera KClock — tam się minutniki
  nazywa i usuwa.
- **Pigułka** po lewej pokazuje najważniejszy aktywny: dzwoniący, potem
  najbliższy końca, potem zatrzymany w połowie; „+N”, gdy jest ich więcej.
- **Dzwonienie** rozwija wyspę na karcie zegara (`expand.onTimer`).

Pułapki `kclockd` (zmierzone na kclock 26.08):

- Właściwości minutnika są oznaczone *emits-change*, ale `kclockd` nie wysyła
  `PropertiesChanged`, tylko sygnały w stylu Qt (`runningChanged`,
  `timeCompletedChanged`…) — mostek nasłuchujący `PropertiesChanged` nie
  widział żadnej zmiany.
- `kclockd` **sam się zamyka**, gdy nic nie odlicza, i wstaje z aktywacji
  D-Bus przy pierwszym wywołaniu. Zniknięcie nazwy to zwykły stan: lista
  zostaje, a przycisk na wyspie sam go obudzi.
- `timers()` zwraca id w formie ścieżki, `removeTimer` chce `uuid()`
  w klamrach (z id ścieżki nic nie robi).
- Wywołanie trafione w chwilę, gdy `kclockd` się zamyka, dostaje
  „not activatable” — mostek ponawia komendę raz po 1,5 s.
- Pozostały czas: `timeCompleted − teraz` przy odliczaniu, `length −
  elapsed()` na pauzie (`timeCompleted` przelicza się przy każdym odczycie).
- Odliczający minutnik wysyła do demona powiadomień stałe powiadomienie
  „Timer 1:59” **co sekundę**, a na koniec „Timer complete”. Wyspa jest tu
  demonem, więc każdy start rozwijał kartę powiadomień i dokładał wpis do
  historii. `NotificationService` połyka oba (po `desktop-entry` =
  `org.kde.kclockd` i `x-kde-eventId` = `timer` / `timerFinished`), dopóki
  wyspa sama pokazuje minutniki — wyłączone `clock.timers` albo padnięty
  mostek przywraca je.

## Powiadomienia i transfery plików

To dwa **różne** mechanizmy i wyspa obsługuje oba, ale każdy inaczej.

### Powiadomienia (org.freedesktop.Notifications)

Wyspa jest **demonem powiadomień zamiast Plasmy** — wbudowany
`NotificationServer` Quickshella. Dzięki temu działają przyciski akcji
i kliknięcie w powiadomienie (akcja domyślna), a aplikacje dostają poprawne
`NotificationClosed`.

Haczyk: Quickshell **nie potrafi wyrwać nazwy** zajętej przez Plasmę, a po
nieudanej próbie nie ponawia. Dlatego trzeba raz wyłączyć aplet powiadomień
Plasmy:

1. Prawy przycisk na zasobniku systemowym → *Konfiguruj zasobnik systemowy…*
   → *Wpisy* → **Powiadomienia** → *Wyłączone*.
2. Sprawdź, że nazwa jest wolna: `busctl --user list | grep Notifications`
   nie powinno nic wypisać.
3. Wyspa sama to zauważy (pyta co `ownerCheckMs`, domyślnie 5 s) i zarejestruje
   serwer — nagłówek karty zmieni się z „Powiadomienia (Plasma trzyma serwer)"
   na „Powiadomienia".

Co z tym tracisz: historię i ustawienia powiadomień w Plasmie („Nie przeszkadzać",
reguły per aplikacja). Historia jest w wyspie (`historyLimit`, domyślnie 30,
tylko w pamięci — znika z restartem).

Treść z markupem (`<b>`, `<a>`, `<img>`) jest sprowadzana do gołego tekstu —
w wyspie nie ma na to miejsca. Ikona: obraz z powiadomienia → `appIcon`
(nazwa z motywu lub ścieżka) → ikona z pliku `.desktop` → dzwonek.

### Otwieranie powiadomienia (jak w Plasmie)

Wiersz historii po najechaniu pokazuje przy prawej krawędzi dwa przyciski:
**otwarcie** wpisu i **zdjęcie** go z historii (czerwony ×, ten sam akcent co
przyciski rozłączania). Świeże powiadomienie otwiera kliknięcie w całą kartę.
Otwarcie — z wiersza czy z dymka — robi zawsze to samo: **akcja domyślna
powiadomienia, potem podniesienie okna**, i zdejmuje wpis, bo sprawa jest
załatwiona. Kliknięcie w resztę wiersza, jak dotąd, tylko go zdejmuje.

Oba sloty przycisków są zarezerwowane zawsze, także w wierszu, którego nie ma
czym otworzyć — inaczej czas i nazwa aplikacji skakałyby w bok przy każdym
najechaniu. Slot łapie hover również wtedy, gdy przycisk jest wygaszony, więc
wjazd kursorem od prawej krawędzi wyłania go pod palcem. Wszystkie trzy okrągłe
przyciski karty (oba w wierszu plus czyszczenie całej historii w nagłówku) to
jeden komponent `CardButton` — różnią się średnicą i kolorem podświetlenia.

W powiadomieniu **nie ma żadnego adresu ani „miejsca"**, do którego można by
skoczyć — `org.freedesktop.Notifications` niesie tylko listę akcji, a wśród nich
umownie nazwaną `default`. To ją wywołuje kliknięcie w dymek Plasmy i to ona
sprawia, że Discord otwiera się na tej rozmowie, a klient poczty na tym mailu.
Wyspa robi więc dokładnie to samo: `invoke()` na akcji `default`, a zaraz po niej
podniesienie okna, bo samo `invoke()` nie daje aplikacji fokusu na Wayland.

Podnoszenie okna idzie **dwiema drogami, zależnie od kompozytora**:

- **Hyprland** (i każdy inny z `wlr-foreign-toplevel-management`): wprost z QML,
  `ToplevelManager` → `Toplevel.activate()`. Zmierzone: lista widzi okna razem
  z `appId` (`kitty`, `zen`), więc żaden podproces nie jest potrzebny.
- **KWin**: `ToplevelManager` widzi tam **zero okien** (KWin nie wystawia tego
  protokołu), więc zostaje `window_activator.py` i D-Bus KWina.

W obu ścieżkach dopasowanie idzie **wyłącznie po `appId`/klasie, nigdy po
tytule** — przy frazie „discord" wygrałaby karta przeglądarki z Discordem
w tytule. Porównujemy zbiór wariantów nazwy (pełne id bez `.desktop` i jego
ostatni człon), bo okno bywa zgłoszone raz jako `org.kde.dolphin`, raz jako
`dolphin`.

**Dlatego powiadomienia nie są tu wygaszane.** `popupDuration` (5 s) odmierza
tylko czas, po którym dymek schodzi z karty — samo powiadomienie zostaje otwarte
tak długo, jak wpis jest w historii. Wcześniej wyspa wołała `expire()`, aplikacja
dostawała `NotificationClosed`, a wraz z nim **znikały akcje**: wpis w historii
dało się już tylko otworzyć na „stronie głównej" aplikacji, nigdy na właściwej
rozmowie. Zamknięcie przychodzi teraz dopiero, gdy wpis zostanie zdjęty, wyleci
poza `historyLimit` albo zamknie go sama aplikacja. (Po wywołaniu akcji Quickshell
zamyka powiadomienie sam — zmierzone: klient dostaje `ActionInvoked`, a po nim
`NotificationClosed` z powodem `2`.)

Wpisy mają własne `id`, nadawane wyłącznie w `pushHistory`, i po nim rozpoznaje
je `removeEntry`. Nie da się inaczej: delegat `ListView` dostaje **kopię** wpisu,
bo model jest tablicą JS i przechodzi przez `QVariant` (zmierzone:
`modelData === history[0]` to `false`). Porównanie tożsamości nie trafiało nigdy,
więc kliknięcie nie kasowało nic — a objaw mylił, bo QObject-y w kopii
(`notification`, `action`) przeżywają konwersję jako wskaźniki i otwieranie wpisu
działało normalnie.

Wpis, którego aplikacja już nie ma otwartego (albo transfer plików), akcji nie ma —
wtedy przycisk robi samo okno: podnosi je lub, gdy go nie ma, uruchamia aplikację.

**Najpierw okno, dopiero potem uruchomienie.** `DesktopEntry.execute()` na
działającej aplikacji nie daje nic widocznego — Discord był otwarty, a klik
nie przełączał na niego — aplikacji bez pilnowania pojedynczej instancji
otworzyłby zaś drugie okno. Dlatego wyspa próbuje najpierw podnieść istniejące
okno przez `window_activator.py`, a `execute()` zostaje fallbackiem na wypadek,
gdy okna nie ma (kod wyjścia `1`), KWin nie odpowiada (`2`) albo kompozytor jest
inny. Kliknięcia stoją w kolejce — jeden proces aktywatora na raz.

Dlaczego osobny skrypt, a nie QML: KWin **nie wystawia**
`wlr-foreign-toplevel-management`, więc `ToplevelManager` Quickshella widzi
zero okien (zmierzone sondą), a plasma-window-management to protokół Waylanda,
do którego QML nie ma dostępu. Zostaje D-Bus KWina i trzy wywołania:

| Obiekt | Metoda | Po co |
| --- | --- | --- |
| `/WindowsRunner` | `org.kde.krunner1.Match(fraza)` | okna pasujące do frazy (runner KRunnera) |
| `/KWin` | `org.kde.KWin.getWindowInfo(uuid)` | `resourceClass`, `resourceName`, `desktopFile` okna |
| `/WindowsRunner` | `org.kde.krunner1.Run(matchId, "")` | aktywacja okna |

`Match` dopasowuje **także po tytule okna**, więc samo jego trafienie niczego
nie dowodzi: przy frazie „discord" wygrałaby karta przeglądarki z Discordem
w tytule. Dlatego każdy kandydat przechodzi przez `getWindowInfo` i liczy się
wyłącznie plik `.desktop` okna albo jego klasa. Id dopasowania ma postać
`<numer>_{uuid}`, a `getWindowInfo` chce samego `{uuid}`.

Fraz do `Match` jest kilka, bo id wpisu `.desktop` nierzadko nie jest tym, co
KWin zna jako klasę okna: Spotify ma id `spotify-launcher`, klasę `Spotify`
i `resourceName` `spotify`. Kolejność: id → `StartupWMClass` → nazwa aplikacji
→ ostatni człon id (`org.kde.dolphin` → `dolphin`).

Ręczny test bez wyspy: `python3 window_activator.py discord discord Discord`
(kod `0` = podniesione, `1` = nie ma okna, `2` = nie ma KWina).

Aplikację rozpoznaje `NotificationService.appIdFor()`: podpowiedź `desktop-entry`
z powiadomienia (pewna) → `DesktopEntries.heuristicLookup()` po nazwie aplikacji
(zgadywanie). Gdy nic nie pasuje — a tak bywa np. przy Brave — slot przycisku
zostaje pusty. Slot jest zarezerwowany **zawsze**, żeby pojawienie się przycisku
nie przesuwało czasu i nazwy aplikacji w wierszu.

Dwie rzeczy zmierzone sondą, obie potrafią zmylić:

- `DesktopEntries` skanuje pliki `.desktop` **asynchronicznie i dopiero przy
  pierwszym dotknięciu**: pierwszy odczyt zwraca 0 wpisów i zarazem rozpala
  skan, a komplet (tu 147) jest półtorej sekundy później. Dlatego id aplikacji
  jest liczone przy wyświetlaniu wiersza, a nie przy zapisie do historii
  (inaczej powiadomienie z pierwszych sekund życia wyspy zapamiętałoby pustkę
  na zawsze), a powiązanie w wierszu przechodzi przez `NotificationService.appCount`
  — to ono jest zależnością, po której wiersz przelicza się, gdy lista dojedzie.
  Samo wołanie funkcji w powiązaniu nigdy by się nie odświeżyło.
- Skan startuje teraz razem z wyspą, więc w logu pojawiają się dwa
  `WARN quickshell.desktopentry: Encountered invalid line in desktop entry (no =) "\t"`.
  To **nie jest** regresja wyspy: samotny tabulator mają w sobie
  `valve-steamvr.desktop` i `valve-vrmonitor.desktop` ze Steama. Kontrolny
  `grep -acE "WARN|ERROR|error:"` daje przez to `2`, nie `0`.

### Transfery plików (org.kde.JobViewServer)

Kopiowanie w Dolphinie, pobieranie przez integrację przeglądarki i inne
zadania KIO **nie są powiadomieniami**. Aplikacja woła
`org.kde.JobViewServer.requestView`, dostaje obiekt i przez
`org.kde.JobViewV3.update({percent, speed, processedBytes, …})` raportuje
postęp (stare aplikacje używają `JobViewV2` z osobnymi metodami `setPercent`,
`setSpeed`…). Ten serwer normalnie trzyma Plasma.

Quickshell nie umie wystawiać własnych obiektów D-Bus, więc serwer to
`kde_jobs_bridge.py` (python-dbus). Prosi o nazwy `org.kde.JobViewServer`
i `org.kde.kuiserver` **z kolejkowaniem** — dopóki trzyma je Plasma, czeka,
a przejmuje je automatycznie w chwili, gdy Plasma je zwolni.
Wyspa dostaje pełne migawki zadania JSON-em linia po linii (jak mostek Discorda).

**Wyłączenie apletu powiadomień nie zwalnia nazwy.** Trzyma ją też menedżer
zadań (pasek postępu na ikonie Dolphina) — `[Jobs] InTaskManager` w
`plasmanotifyrc`, domyślnie włączone. Odebrać jej się nie da: Plasma
rejestruje nazwę bez zgody na podmianę. Dlatego, póki nazwa jest u Plasmy,
mostek **podgląda** jej ruch: łączy się drugi raz i woła
`org.freedesktop.DBus.Monitoring.BecomeMonitor` z regułami na `requestView`,
odpowiedzi od `org.kde.JobViewServer` i wywołania `JobViewV2`/`V3`. Klient
mówi do Plasmy jawnym tekstem, więc widzimy dokładnie to, co ona. Ścieżkę
widoku daje odpowiedź na `requestView`, parowana po `(klient, serial)`.

- Podglądanego zadania **nie da się anulować**: `cancelRequested` to sygnał
  serwera, a klient słucha go tylko od właściciela nazwy. Mostek wysyła takie
  zadania z `killable: false`, żeby karta nie miała martwego przycisku.
  Chcesz anulowania z wyspy — wyłącz postęp w menedżerze zadań
  (Ustawienia → Powiadomienia → Postęp aplikacji), nazwa przejdzie na mostek.
- Filtr monitora **musi zwracać `HANDLED`**. Nieobsłużone wywołanie metody
  libdbus kwituje sam błędem `UnknownMethod`, a monitor nie może nic wysłać —
  broker zrywa mu wtedy połączenie. Z tego samego powodu pytania (PID klienta)
  idą przez drugie, zwykłe połączenie.
- `sender='org.kde.JobViewServer'` w regule działa i na odpowiedziach —
  dbus-broker dopasowuje po nazwie, którą nadawca trzyma. Bez tego monitor
  ciągnąłby każdą odpowiedź z magistrali.
- Zadanie trwające przed startem mostka (przeładowanie wyspy!) nie ma
  `requestView`, więc powstaje przy pierwszym `update` z nazwą procesu
  klienta i `attached: true` — wyspa nie rozwija się wtedy na kartę.
  Aktualizacje V3 to delty (głównie `speed`/`processedBytes`, `percent` co
  kilka sekund), więc taki wpis dopełnia się stopniowo.
- Gdy Plasma zniknie, jej widoki przepadają — zadania kończą się z
  `discarded: true`, bez wpisu „Ukończono" w historii.

Pułapki, które kosztowały:

- python-dbus szuka metody po **nazwie atrybutu klasy** i dopiero potem
  sprawdza interfejs. `terminate` (V2 i V3) oraz `requestView` (V1 i V2) mają
  te same nazwy w różnych interfejsach, więc stara wersja siedzi w klasie
  bazowej, nowa w pochodnej — wyszukiwanie idzie po MRO. Sygnały nazwę biorą
  z `__name__` w chwili dekoracji, więc te podmienia się przed dekoracją.
- `kioclient copy` **nie rejestruje zadania** w JobViewServerze (nie używa
  KUiServerJobTracker), więc nie nadaje się do testów. Realny test to Dolphin.
  Bez Dolphina protokół sprawdza fałszywy klient na prywatnej magistrali
  (`dbus-run-session`), tak samo cały serwer powiadomień z `notify-send`.
- Klient, który zniknie z magistrali bez `terminate`, zostawiłby zadanie na
  zawsze — mostek nasłuchuje `NameOwnerChanged` i sam je kończy.

Ręczny test mostka: uruchom `python3 kde_jobs_bridge.py` na prywatnej
magistrali (`dbus-run-session`) i wołaj `requestView` z drugiego procesu.

## Łączność (Wi‑Fi, Bluetooth)

Czwarta karta jest **podglądem i szybkim przełącznikiem**; wszystko, co wymaga
wpisywania, dzieje się w nakładkach.

- **Karta**: przełączniki Wi‑Fi i Bluetooth, nazwa aktualnej sieci z siłą sygnału
  i lista **sparowanych** urządzeń (kliknięcie łączy / rozłącza), z **połączonymi
  na górze**. Kliknięcie
  w wiersz Wi‑Fi otwiera nakładkę Wi‑Fi, w wiersz Bluetooth albo w `+` nad listą
  — nakładkę Bluetootha.
- **Nakładka** zastępuje całą karuzelę i rozciąga wyspę do 620 × 360 px. Nie jest
  kartą: jako pozycja listy kart dałaby się przewinąć kółkiem w trakcie wpisywania
  hasła. Zamyka ją `Escape`,
  strzałka w lewo albo zjechanie kursorem.

### Nakładka Wi‑Fi

Po lewej lista sieci (siła sygnału słupkami, kłódka, „zapisana"), po prawej
formularz. Pola zależą od tego, co wybrano:

| Sytuacja | Pola |
| --- | --- |
| sieć zapisana | brak — hasło już jest, zostaje „Połącz" / „Rozłącz" / „Zapomnij" |
| WPA/WPA2/WPA3 | hasło (z podglądem), „łącz automatycznie" |
| WEP | klucz, „łącz automatycznie" |
| otwarta / OWE | sama zgoda |
| **sieć ukryta** | nazwa (SSID), wybór zabezpieczeń, dalej jak wyżej |
| **802.1X** | metoda EAP, tożsamość, tożsamość anonimowa, hasło, uwierzytelnianie wewnętrzne, certyfikat CA |

Skaner (`WifiDevice.scannerEnabled`) chodzi **tylko przy otwartej nakładce** —
ciągłe skanowanie przerywa transmisję na karcie. Zmierzone: bez skanera widać
1 sieć (tę połączoną), ze skanerem 15.

Dlaczego część połączeń idzie przez `nm_connect.py`, a nie przez Quickshell:
`WifiNetwork` daje tylko `connectWithPsk(psk)` dla sieci **widocznej**, a
`connectWithSettings()` chce obiektu `NMSettings`, którego **nie da się utworzyć
z QML** (typ nie jest eksportowany — sprawdzone w `qmltypes`). Sieć ukryta,
802.1X i wybór „łącz automatycznie" muszą więc iść po D-Bus do NetworkManagera.
Podział: sieć **znana** → `network.connect()` (nie zakłada drugiego profilu),
sieć **nowa** → `nm_connect.py`.

Sekrety idą do pomocnika **JSON-em na stdin**, nie w `argv`: `/proc/<pid>/cmdline`
czyta na Linuksie każdy proces tego samego użytkownika, a tam byłoby hasło.

### Nakładka Bluetooth i parowanie

Po lewej lista urządzeń — **połączone na górze**, potem sparowane, potem
znalezione przy skanowaniu (w grupach alfabetycznie, żeby wiersze nie
przestawiały się same przy każdej zmianie sygnału). Po prawej albo szczegóły
wybranego urządzenia, albo pytanie agenta.

Urządzenia bez prawdziwej nazwy są odsiewane. BlueZ wstawia im w nazwę własny
adres, ale z **myślnikami** (`07-2A-34-13-BE-04`), podczas gdy `address` ma
dwukropki — przez co porównanie „nazwa to adres" długo nie trafiało i lista
puchła od surowych adresów. Zmierzone przy jednym skanowaniu: 24 urządzenia
z BlueZ, 6 z prawdziwą nazwą. Pola urządzenia: nazwa
(alias BlueZ, zatwierdza `Enter`), „zaufane", „zablokowane", „może wybudzać
komputer", bateria; akcje: „Sparuj" / „Połącz" / „Rozłącz" / „Zapomnij".
Pod listą przełącznik „widoczny dla innych" (`adapter.discoverable`).

**Bez własnego agenta parowanie nie działa w ogóle.** `Quickshell.Bluetooth` daje
`device.pair()`, ale nie daje agenta — a bez agenta BlueZ nie ma kogo zapytać
o PIN i parowanie kończy się natychmiastowym `org.bluez.Error.AuthenticationCanceled`.
Normalnie agenta trzyma aplet pulpitu (bluedevil w KDE, blueman w GNOME);
na Hyprlandzie nie ma żadnego — zmierzone przez `AgentManager1`, gdzie nic nie
było zarejestrowane. Dlatego wyspa wystawia własnego (`bt_agent_bridge.py`,
zdolność `KeyboardDisplay`).

Pytania, które agent obsługuje:

| `kind` | Co widać |
| --- | --- |
| `pin` | pole na kod (1–16 znaków) |
| `passkey` | pole na sześć cyfr |
| `confirm` | sześć cyfr do porównania z ekranem urządzenia, „Zgadza się" / „Odrzuć" |
| `authorize` | zgoda bez kodu („just works") |
| `service` | zgoda na usługę, z UUID-em |
| `display-pin`, `display-passkey` | kod **do przepisania na urządzeniu**, bez odpowiedzi |

Pytanie potrafi przyjść, gdy parowanie zaczyna **urządzenie** (klawiatura,
telefon), a nie my — wtedy wyspa sama otwiera nakładkę Bluetootha, ale tylko przy
zamkniętej nakładce: wyrwanie panelu Wi‑Fi w trakcie wpisywania hasła skasowałoby
to, co użytkownik już wpisał.

Zamknięcie nakładki w trakcie pytania jest **odmową**, nie zniknięciem — inaczej
po stronie BlueZ zostałoby wiszące wywołanie D-Bus aż do jego limitu czasu.

Zmierzone (prywatna magistrala, agent wołany jak przez BlueZ): `RequestPinCode`
zwraca wpisany kod, `RequestPasskey` liczbę, `RequestConfirmation` /
`AuthorizeService` pustą odpowiedź, odmowa → `org.bluez.Error.Rejected`,
a niecyfrowy klucz też → `Rejected` zamiast wyjątku. Wywołań `Agent1` **nie da
się zasymulować na magistrali systemowej** — polityka przepuszcza tam tylko
`bluetoothd` (dostaje się „Access denied").

Ustawienia:

| Plik | Właściwość | Domyślnie | Znaczenie |
| --- | --- | --- | --- |
| `ConnectivityCard.qml` | `rowHeight` | `28` | Wysokość wiersza listy urządzeń (px). |
| `ConnectivityCard.qml` | `leftColumnWidth` | `168` | Szerokość kolumny z przełącznikami (px). |
| `BluetoothPanel.qml` | `scanDurationMs` | `30000` | Po tylu ms skanowanie samo się kończy. |
| `BluetoothPanel.qml` | `listWidth` | `264` | Szerokość listy urządzeń w nakładce (px). |
| `WifiPanel.qml` | `listWidth` | `264` | Szerokość listy sieci w nakładce (px). |
| `NetworkService.qml` | `connectTimeoutMs` | `25000` | Po tylu ms przestajemy pokazywać „łączę". |
| `BluetoothService.qml` | `restartDelayMs` | `3000` | Odczekanie przed restartem mostka agenta. |
| `bt_agent_bridge.py` | `REPLY_TIMEOUT_MS` | `120000` | Siatka bezpieczeństwa, gdyby wyspa zniknęła w trakcie pytania. |

Dlaczego przełącznik Bluetootha idzie przez `rfkill`: wyłączony Bluetooth w KDE
to blokada rfkill, a zablokowany adapter ignoruje `enabled = true` (BlueZ zwraca
`Error.Blocked`). Włączanie robi `rfkill unblock bluetooth` (bez roota), po czym
BlueZ z `AutoEnable` sam podnosi adapter; wyłączanie ustawia `enabled = false`
i blokuje rfkill, żeby aplet KDE pokazywał to samo, co wyspa. Cała ta ścieżka
mieszka w `BluetoothService`, żeby karta i nakładka nie miały dwóch kopii.

Zmierzone: moduły Quickshella ładują dane asynchronicznie — adapter pojawia się
1–6 s po starcie, a tuż po pojawieniu zgłasza przejściowo stan `Enabling`
(karta pokazuje wtedy „Przełączanie…" i blokuje przełącznik na ułamek sekundy).

### Klawiatura

Formularze wymagają klawiatury, a layer-shell dostaje ją tylko wtedy, gdy o nią
poprosi. Wyspa bierze ją **wyłącznie na czas nakładki**
(`WlrLayershell.keyboardFocus`):

- nakładka otwarta → `Exclusive`,
- poza nakładką → `None`.

`Exclusive`, a nie `OnDemand`, bo `OnDemand` daje klawiaturę dopiero po
kliknięciu w powierzchnię — a pole formularza bierze kursor samo
(`fPsk.take()`) i wtedy nie dostałoby ani znaku. `None` poza nakładką, żeby
wyspa nie przykrywała skrótów kompozytora. Ukrycie wyspy skrótem zamyka nakładkę
z tego samego powodu: schowane okno z `Exclusive` zjadałoby wszystkie klawisze.

## AirPodsy

Karta na lewo od muzyki, **tylko gdy słuchawki są połączone**: baterie lewej,
prawej i etui, przełącznik trybu (wyłączone / redukcja / przezroczystość /
adaptacyjny) i przełącznik pauzy po wyjęciu z ucha. Stan mówią ikony:
słuchawka niebieska = w uchu, jasna = poza uchem, ciemna = w etui,
błyskawica = ładuje; nazwa trybu stoi w nagłówku.

**Pauza po wyjęciu** (domyślnie włączona, zapis w
`~/.config/PluDynamicIsland/airpods.json`): wyjęcie słuchawki pauzuje muzykę,
włożenie wznawia — tylko to, co wyspa sama zapauzowała, i tylko gdy w uszach
jest znów tyle słuchawek, ile przed pauzą. Działa wyłącznie wtedy, gdy
domyślne wyjście dźwięku to AirPodsy (nazwa sinka `bluez_output.<adres>`) —
muzyka z głośników nie staje, bo ktoś zdjął słuchawki leżące obok. Ręczne
play/pauza albo rozłączenie słuchawek kasuje zamiar wznowienia. Po połączeniu słuchawek
wyspa rozwija się na tej karcie na `airPodsNoticeDuration` i wraca do poprzedniej.

Dane idą własnym protokołem Apple (AAP) po kanale L2CAP (PSM `0x1001`), którego
BlueZ nie wystawia, a Quickshell nie umie otworzyć — robi to `airpods_bridge.py`
(protokół za [LibrePods](https://github.com/kavishdevar/librepods)). Mostek
chodzi stale i sam pilnuje BlueZ przez D-Bus: urządzenie z usługą
`74ec2172-0bad-4d01-8f77-997b2be0722a` połączone → otwiera kanał, handshake,
prośba o powiadomienia; rozłączone → zamyka. Bez roota.

Zmierzone na AirPods A3439 (product id `0x2030`, firmware 1.0.0):

- Wszystko przychodzi **samo, na żywo** (ucho, tryb, bateria) w ciągu ~1 s od
  zdarzenia — nie trzeba odpytywać.
- Zmiana trybu z komputera: potwierdzenie po 1,0–1,6 s. Karta podświetla
  wybrany tryb przygaszony, dopóki słuchawki go nie potwierdzą
  (`modeConfirmTimeoutMs` w `AirPodsService.qml`).
- Wyjęcie jednej słuchawki **samo** przełącza tryb na „wyłączone", a włożenie
  wraca do poprzedniego. Karta pokazuje to, co raportują słuchawki.
- Pakiet ucha mówi o słuchawce „głównej" i „drugiej", nie lewej i prawej.
  Główna = pierwsza słuchawka w pakiecie baterii (zmierzone: główna w etui →
  ładuje się prawa, a prawa szła w pakiecie pierwsza). Nie sprawdzone, czy
  kolejność idzie za zamianą głównej — gdyby lewa i prawa zamieniały się
  miejscami przy wyjmowaniu, tu jest przyczyna.
- Etui raportuje baterię tylko otwarte i ze słuchawką w środku; przez chwilę
  po otwarciu przychodzi `255` (nieznane). Poza tym status `04` = nie raportuje,
  karta trzyma wtedy ostatni odczyt przygaszony.
- **Klik w nóżkę**: AirPodsy 5 nie rozpoznają same podwójnego/potrójnego
  kliku — każde wciśnięcie idzie osobno jako AVRCP play/pauza, a gest liczy
  host. KDE wykonywało każde od razu (podwójny klik = pauza + wznowienie;
  zmierzone przez `kglobalaccel` na D-Bus). Mostek na czas połączenia
  rejestruje w BlueZ własny odtwarzacz (`Media1.RegisterPlayer`, jak
  `mpris-proxy`) — przyciski trafiają wtedy do niego, a nie na klawiaturę
  (zmierzone: KDE nie dostaje wtedy nic). Gest: 1 = play/pauza, 2 = następny,
  3 = poprzedni, zamknięty po `STEM_GAP_MS` = 700 ms ciszy. Zmierzone odstępy
  w geście: 0,39–0,56 s. Przytrzymanie nóżki (zmiana trybu) robią słuchawki
  same. Rejestracja przejmuje przyciski **wszystkich** słuchawek na adapterze,
  więc trwa tylko przy połączonych AirPodsach.
- **Otwarty kanał to jeszcze nie sesja.** Połączenie, które trafiło
  w zestawianie A2DP (w logu bluetoothd `avdtp … Connection refused` w tej
  samej sekundzie), zostało przyjęte, ale słuchawki nie odpowiedziały na nic,
  nawet na handshake. Drugi klient też nie dostał ani bajtu, a karta stała
  bez baterii i bez czujnika ucha przez 30 min. Żywe słuchawki odpowiadają
  po 0,07–0,09 s, więc mostek ogłasza połączenie dopiero po pierwszym
  pakiecie, a po `SILENCE_TIMEOUT_MS` = 4 s ciszy zamyka kanał i ponawia.
  Kolejność handshake'u nie ma znaczenia: „wszystko naraz”, „handshake,
  odpowiedź, reszta” i „2 s ciszy, potem wszystko” działały tak samo.
- Dwa klienty AAP naraz (np. dwie instancje wyspy) działają obok siebie.
  LibrePods razem z wyspą — niesprawdzone.

Ręczny test mostka bez wyspy (stdin EOF kończy go czysto):

```sh
python3 airpods_bridge.py
(sleep 5; echo '{"cmd":"mode","value":"transparency"}'; sleep 3) | python3 airpods_bridge.py
```

## Wizualizacja dźwięku (cava)

Słupki w zwiniętej pigułce to spektrum z **cavy** — Quickshell nie ma własnego
FFT, więc dane idą z podprocesu.

Wymaga pakietu `cava`. Bez niego (albo gdy proces nie wstanie) wyspa po dwóch
nieudanych próbach wraca do zwykłej zielonej kropki statusu — nic się nie psuje.

Szczegóły, na które trzeba uważać przy konfiguracji cavy w trybie `raw`:

- `channels = mono` w `[output]` — przy stereo cava **wymaga parzystej liczby
  słupków** i inaczej odmawia startu.
- Cava potrafi wypluć na stdout sekwencję tytułu terminala, więc każda klatka
  jest walidowana i skażone są pomijane.
- Polecenie kończy się na `exec cava`, żeby podmienić powłokę na cavę —
  bez tego Quickshell ubijałby `sh`, a cava zostawałaby sierotą.
- **Nie da się rozpoznać własnego zatrzymania po kodzie wyjścia.** Quickshell
  ubija proces SIGTERM-em, co daje `exitCode 15` / `CrashExit` — nie do
  odróżnienia od cavy, która padła sama. Dlatego serwis trzyma jawną flagę
  intencji (`stopCava()`), a nie zgaduje z kodu. Bez tego każda pauza dłuższa
  niż karencja liczyła się jako awaria i po dwóch takich wizualizacja
  wyłączała się na dobre.

Proces chodzi **tylko gdy coś faktycznie gra** (`CavaService.wanted`), z 5 s
karencji, żeby pauza w utworze nie kosztowała restartu i ponownej nauki
`autosens`.

### Żwawość słupków

Wygładzanie siedzi w **dwóch** miejscach — parser nie rusza danych w żaden
sposób poza skalowaniem `n / 100`:

| Pokrętło | Gdzie | Domyślnie | Efekt |
| --- | --- | --- | --- |
| `noiseReduction` | `CavaService.qml` | `35` | Filtry integral + gravity w cavie, 0–100. Cava sama domyślnie daje 77, co wygląda zaspanie. |
| `framerate` | `CavaService.qml` | `60` | Filtr cavy liczy się per klatka, więc wyższy framerate **sam w sobie** przyspiesza reakcję. |
| `spectrumSmoothingMs` | `DynamicIsland.qml` | `28` | Animacja wysokości słupka. Musi być krótsza niż odstęp klatek (~17 ms przy 60 fps), inaczej słupek nigdy nie dobiega do celu. |

Zmierzone na muzyce (punkty zmiany na sekundę, zakres 0–100):

| fps | `noiseReduction` | zmienność/s |
| --- | --- | --- |
| 30 | 77 (domyślne cavy) | 66 |
| 60 | 50 | 171 |
| **60** | **35** | **~190** ← ustawione |
| 60 | 15 | 252 |

Poniżej ~15 skok między klatkami przekracza 4 punkty i pięć 2-pikselowych
słupków zaczyna migotać.

## Korektor (lsp-plugins)

Na karcie muzyki, obok tytułu, stoi mały **wizualizator** — te same słupki
z cavy co w pigułce, w kolorach okładki. Klik w niego zamienia wyspę
(440 × 250) w **korektor**: 10 pasm co oktawę (31 Hz – 16 kHz, ±12 dB,
krok 0,5 dB), gotowe ustawienia (Płasko, Bas, Soprany, Wokal, Rock, Pop,
Elektronika, Jazz, Klasyka, Mowa) i własne.

- **Suwak**: klik ustawia wartość tam, gdzie kliknięto, przeciąganie ją
  zmienia, podwójny klik wraca do 0 dB, kółko to 1 dB na ząbek.
- **Własne ustawienia**: `+` zapisuje bieżące pasma jako „Własny N" (do 8).
  Poprawianie suwaków przy wybranym własnym zmienia je na bieżąco; przy
  gotowym — stan przechodzi w „Własne ustawienia" i gotowe zostaje nietknięte.
  Krzyżyk na zaznaczonym własnym go usuwa (pasma zostają). Nazwę zmienisz
  w `~/.config/PluDynamicIsland/equalizer.json` — wyspa czyta plik na żywo.
- **Przełącznik** w nagłówku włącza i wyłącza korektor. Dotknięcie suwaka albo
  ustawienia włącza go sam — suwak bez słyszalnego skutku wygląda na zepsuty.
  Włączony korektor poznasz po obwódce wizualizatora w kolorze widma.
- Krzywa pod suwakami to suma filtrów (wzory RBJ) — przybliżenie kształtu,
  które pokazuje, że sąsiednie podbicia sumują się ponad wartość suwaka.

Wymaga `lsp-plugins-lv2` (wtyczka `para_equalizer_x16_stereo`) i WirePlumbera
0.5+. Bez wtyczki filtr nie wstaje, a panel pisze to w nagłówku; ponowne
włączenie przełącznikiem to nowa próba.

### Jak to jest wpięte

Filtr to proces `pipewire -c` z modułem **filter-chain**, dziecko wyspy, z wtyczką
LV2 jako węzłem grafu. Wejście filtra ma `filter.smart = true` — WirePlumber
sam wpina je przed **domyślne** wyjście i przenosi przy zmianie wyjścia.
To inaczej niż w EasyEffects, gdzie wirtualny sink zostaje domyślnym:

- domyślnym wyjściem zostaje prawdziwe urządzenie, więc głośność, pigułka
  wyjścia i wykrywanie AirPodsów działają bez zmian,
- cava słucha monitora urządzenia, więc widmo pokazuje dźwięk **po** korekcji,
- wyłączony korektor (albo zamknięta wyspa) = brak procesu, strumienie
  wracają prosto do urządzenia (zmierzone: przepinają się same).

Zmiana pasm nie restartuje procesu: idzie w locie przez
`pw-cli set-param island_eq Props '{ params = [ "eq:g_0" … ] }'`, najwyżej co
40 ms przy przeciąganiu (jeden `pw-cli` to ~5 ms). LSP przyjmuje wzmocnienia
**liniowo**, nie w dB (port `g_N`: 0,0158–63). Przy `equalizer.autoHeadroom`
wejście jest ściszane o największe podbicie (`g_in`), żeby bas nie przesterował
wyjścia.

Zmierzone tonem 1 kHz przez filtr (na wyciszonym wyjściu wbudowanym):
płasko −23,8 dBFS, pasmo 1 kHz na +12 dB → −11,8 dBFS, `g_out` = 0,1 w locie
→ −31,8 dBFS.

Korektor wyspy jest widoczny jako „Korektor wyspy" w mikserach PulseAudio
(aplet głośności Plasmy, pavucontrol) — to jego wejście. Wyspa ukrywa go
z własnej listy wyjść.

## Głośność

Głośność siedzi w pigułce wyjścia na karcie muzyki — tej samej, która pokazuje,
dokąd leci dźwięk. Pigułka robi podwójną robotę:

- **tło wypełnia się** do poziomu głośności, a obok nazwy stoi procent
  („`ALC3266 Analog · 45%`"),
- **kółko** nad pigułką zmienia o `volumeStep` (domyślnie 3%) i jest połykane,
  więc nie przełącza karty jak kółko w innych miejscach wyspy,
- **klik w ikonę** (lewe 22 px) wycisza i odcisza — wyciszone poznasz po
  czerwonej przekreślonej ikonie i przygaszonym procencie,
- **klik w resztę** pigułki dalej przełącza wyjście, jak przedtem,
- **środkowy przycisk** w dowolnym miejscu pigułki otwiera [mikser](#mikser),
- podgłośnienie wyciszonego wyjścia samo je odcisza — inaczej procent rośnie,
  a z głośników dalej nic nie leci.

Skala to 0–1 liniowo, ta sama co w `wpctl get-volume` (zmierzone: 0,75 po obu
stronach). Głośność dotyczy **wyjścia**, nie odtwarzacza — działa też wtedy,
gdy nic nie gra (pigułka jest wtedy na karcie „Nic nie gra").

### Mikser

Środkowy przycisk na pigułce wyjścia rozwija wyspę w mikser (440 px szerokości,
wysokość za liczbą aplikacji, od 167 do 343 px): głośność wyjścia, a pod nią po
wierszu na aplikację, alfabetycznie. Więcej niż 5 aplikacji — lista się przewija.

- **suwak** przeciąga się myszą albo zmienia kółkiem (ten sam krok co pigułka),
- **klik w ikonę** wycisza; podgłośnienie wyciszonej aplikacji ją odcisza,
- **zamyka** strzałka, środkowy przycisk w dowolnym miejscu panelu i zjechanie
  kursorem z wyspy.

Wiele strumieni jednej aplikacji (karty przeglądarki) to jeden wiersz: suwak
ustawia wszystkie naraz i pokazuje najgłośniejszy. Głośności aplikacji między
uruchomieniami pamięta WirePlumber, więc wyspa ich nie zapisuje.

### Zerknięcia

Krótki komunikat w zwiniętej pigułce: pigułka rośnie (44 px wysokości,
szerokość z treści, 168–380 px), pigułki rozmowy i udostępniania na ten czas
znikają, a wyspa się **nie** rozwija. Wszystkie idą przez jedną kolejkę
w `GlanceService`:

| Źródło | Priorytet | Czeka w kolejce | Czas |
| --- | --- | --- | --- |
| głośność, jasność, Caps / Num Lock | 4 | nie | `volume.noticeMs`, `glances.hudMs` |
| ładowarka | 3 | 3 s | `battery.chargerNoticeMs` |
| mikrofon / kamera | 2 | 5 s | `privacy.glanceMs` |
| koniec komendy, IPC | 1 | 60 s | `glances.commandMs`, `glances.ipcMs` |

Wyższy priorytet wypiera bieżące zerknięcie, a to wraca po nim z **resztą**
swojego czasu (z pełnym komenda wyparta dwa razy pokazała się trzy razy po 4 s
— zmierzone); jeśli zostało mniej niż 1,2 s, nie wraca wcale. Ten sam klucz
podmienia treść na miejscu (kolejne naciśnięcia klawisza głośności to jedno
zerknięcie). Między dwoma zerknięciami z kolejki jest 380 ms przerwy, żeby było
widać, że to dwa komunikaty. Rozwinięcie wyspy zdejmuje bieżące — skoro
sięgasz po kartę, to jej chcesz — a kolejka czeka do zwinięcia.

**Z dowolnego skryptu** (ikona z `IslandIcon.qml`, nieznana → dzwonek; puste
pole znika):

```sh
qs -p ~/PluProjects/PluDynamicIslandQuickshell ipc call island glance check "Kopia gotowa" "12 GB"
```

**Koniec długiej komendy** — w `~/.zshrc`:

```sh
source ~/PluProjects/PluDynamicIslandQuickshell/integrations/island.zsh
```

Po komendzie dłuższej niż `ISLAND_CMD_MIN` (10 s) wyspa pokazuje ✓ albo ✗
z kodem wyjścia, komendę i czas. Pomija Ctrl+C / Ctrl+Z i programy
interaktywne (`ISLAND_CMD_IGNORE`: edytory, `less`, `ssh`, `htop`…) —
porównywane z pierwszym słowem po `sudo` / `env` / `VAR=…`. Oba ustawienia
nadpisuje się przed `source`. `qs ipc` idzie w tle i odpięte, więc prompt na
nie nie czeka.

### Jasność i Caps Lock

`hud_bridge.py`. **Jasność** na KDE idzie z PowerDevil
(`org.kde.ScreenBrightness`, sygnał `BrightnessChanged`) — obejmuje też
monitory zewnętrzne przez DDC, a na desktopie `/sys/class/backlight` jest
pusty. Jeden krok jasności daje sygnał osobno dla każdego ekranu (zmierzone:
dwa), co zerknięcie łączy kluczem. Przyciemnianie przy bezczynności idzie w
Plasmie 6.7 osobnym mnożnikiem (`setDimmingRatio`), nie przez jasność, więc
nie powinno dawać zerknięcia. Bez PowerDevil (Hyprland na laptopie) mostek
obserwuje `/sys/class/backlight/*` przez inotify.

**Caps Lock** to dioda klawiatury w `/sys/class/leds/*::capslock` — klient
Waylanda bez fokusu klawiatury nie dostaje stanu modyfikatorów, a
`/dev/input` wymaga grupy `input`. Dioda nie zgłasza zmian, więc mostek
odpytuje ją co 150 ms (odczyt pliku sysfs, bez procesów). Póki Caps Lock jest
włączony, w zwiniętej pigułce stoi mała ikonka (`glances.capsIndicator`).
Klawiatura bez diody Caps Lock = brak zerknięcia (mostek mówi to w logu).

**Num Lock** tą samą drogą (`*::numlock`), tylko zerknięcie — bez stałej
ikonki, bo Num Lock jest zwykle włączony i wisiałaby w pigułce cały czas.

### Pasek głośności w zwiniętej pigułce

Zmiana głośności **spoza wyspy** — klawiszami multimedialnymi, z pavucontrol,
czymkolwiek — to [zerknięcie](#zerknięcia) z paskiem na `volumeNoticeDuration`
(1,4 s): ikona, poziom i procent, pigułka 280 × 44 (zmierzone sondą). Ma
najwyższy priorytet, bo to odpowiedź na własny ruch: wypiera każde inne
zerknięcie, które wraca po nim.

Pasek NIE pokazuje się, gdy wyspa jest rozwinięta: widać wtedy pigułkę wyjścia
z tą samą informacją, a przykrycie karty paskiem byłoby krokiem wstecz.

Pierwszy odczyt po starcie i po przełączeniu wyjścia **nie** liczy się jako
zmiana: wartość skacze wtedy z zera na rzeczywistą albo na głośność innego
urządzenia, a wyspa mrugałaby paskiem bez powodu. Zmierzone: zero fałszywych
wyzwoleń przez pierwsze 7 s po starcie, mimo że głośność idzie w tym czasie
z 0% na 63%.

Obrót kółka jest **sumowany** do pełnego ząbka (`volumeWheelDelta`, 120 jednostek
`angleDelta`), a nie stosowany od razu — tak samo jak przy przewijaniu kart.
Bez tego touchpad, który przysyła drobne porcje po kilka-kilkanaście jednostek,
zmieniał głośność o cały krok na KAŻDE zdarzenie: zmierzone, jedno machnięcie
palcem (12 zdarzeń po 10 jednostek) dawało **+60%** zamiast +3%. Stąd wrażenie,
że w nic nie da się trafić. Wynik jest też zaokrąglany do pełnego procentu, żeby
ten sam ruch dwa razy dawał ten sam wynik.

Dlaczego nie osobny suwak: pierwsza wersja miała własny wiersz z suwakiem
i podniosła kartę muzyki ze 118 na 140 px, co było zauważalnie za dużo.
Zmierzone: kolumna tytułu ma **202 px**, sama pigułka zajmuje 119 px, więc na
suwak obok zostawało tylko ~75 px — za ciasno na wygodne chwytanie. Pigułka
z wypełnieniem mieści się w 151 px i **nie kosztuje ani piksela wysokości**.

## Aktualizacje

Przy starcie wyspy (prawdziwym — nie przy przeładowaniu po edycji pliku)
`UpdateService` robi `git fetch origin master`. Jeśli na `master` są commity,
których nie ma lokalnie, wyspa sama się rozwija z ich listą i pyta
„Zaktualizować teraz?”:

- **Tak** — `git merge --ff-only` do commita z listy (bez ponownego fetcha,
  więc dokładnie do tego, co było widać). Quickshell przeładowuje wyspę sam,
  a panel pokazuje na chwilę „Zaktualizowano”.
- **Nie** — ten commit jest pomijany na stałe
  (`~/.config/PluDynamicIsland/update.json`); pytanie wróci przy następnym
  nowym commicie.

Aktualizacja odmawia (z powodem w panelu) przy: zmianach w śledzonych plikach,
lokalnych commitach, których nie ma na `master`,
i innej gałęzi. Nieśledzone pliki nie przeszkadzają — chyba że nowy commit
dodaje plik o tej samej nazwie; wtedy git odmawia sam. Nic nie jest stashowane ani scalane — takie repo trzeba
zaktualizować ręcznie. Na innej gałęzi niż `master` sprawdzania nie ma wcale.
Brak sieci przy starcie: do 5 prób co minutę. Wyłączenie: `updates.check: false`.

## Uwaga o MPRIS

Przeglądarki wystawiają czasem **dwa** wpisy MPRIS dla jednej karty (np. surowy
Brave i `plasma-browser-integration`). Wyspa punktuje kandydatów —
gra (4) + ma tytuł (2) + ma okładkę (1) — i bierze najlepszego, więc trafia na ten
z czystym tytułem i okładką.

## Do zrobienia

- Cień pod wyspą (`MultiEffect` wymaga paddingu warstwy — pominięte, żeby nie
  ryzykować renderu).
- Podpięcie powiadomień (`Quickshell.Services.Notifications`) pod ten sam
  mechanizm `notice`.
- Głośność / wskaźnik baterii w widoku zwiniętym.
- Discord: uczestnicy kanału z avatarami i wskaźnikiem mówienia
  (`SPEAKING_START/STOP`), auto-rozwinięcie przy wejściu/wyjściu osób —
  świadomie pominięte, wyspa ma nie otwierać się sama od Discorda.
