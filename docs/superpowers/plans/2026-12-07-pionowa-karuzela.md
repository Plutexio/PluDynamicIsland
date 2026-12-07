# Pionowa karuzela kart — plan wdrożenia

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Karty rozwiniętej wyspy przewijają się góra/dół, ułożone jak lista (każda własna wysokość + stały odstęp).

**Architecture:** `cardStrip` staje się kolumną slotów o wysokości swojej karty; przesunięcie `stripOffset` = środek aktywnej karty w kolumnie, `cardStrip.y` liczone z ANIMOWANEJ wysokości wyspy. `CardSlot` dostaje pozycję/wysokość z zewnątrz i liczy głębię w pionie. Kropki stron pionowo przy prawej krawędzi.

**Tech Stack:** QML (Quickshell 0.3.1, Qt 6.11), bez kroku budowania.

**Spec:** `docs/superpowers/specs/2026-12-07-pionowa-karuzela-design.md`

## Global Constraints

- Brak `qmldir`; nowy komponent zapisywany przed plikiem, który go używa.
- Sondy w KOPII projektu (`$SCRATCH/island`), nie w tym katalogu — instancja użytkownika przeładowuje go na żywo.
- `x`/`y` paska musi zostać powiązaniem; animuje się tylko `stripOffset`, i tylko przy `animateCardChange`.
- Trzy geometrie (wizualna / zasięg / zawartość), maska, hover, nakładki, korektor, mikser, aktualizacje — bez zmian.
- Kółko: w dół (ujemne `angleDelta.y`) albo w prawo = następna karta — bez zmian.
- Komentarze po polsku, tłumaczą „dlaczego”.
- Czysty log: `grep -acE "WARN|ERROR|error:"` = tylko znane ostrzeżenia `desktopentry` (+ ostrzeżenie o Qt 6.12.1, niezależne).

## Review Focus

- Karta zmieniająca wysokość, gdy jest aktywna (zegar z minutnikami, powiadomienia popup 118 ↔ historia 170): aktywna karta zostaje wyśrodkowana, sąsiad nie wjeżdża w wyspę.
- Karta NAD aktywną zmienia wysokość (np. zegar przy otwartych powiadomieniach): aktywna nie może drgnąć — `cardOffsets` się przesuwa, `stripOffset` razem z nim.
- Połączenie/rozłączenie AirPodsów (karta wchodzi na indeks 0): bez przejazdu paska (`animateCardChange` gaśnie przed zmianą — istniejąca logika).
- Przestrzelenie sprężyny wyspy (OutBack, ~3%) przy niskiej karcie: sąsiad nie mignie na krawędzi — `cardGap` > przestrzelenie.
- Podgląd okładki: lot startuje z miejsca okładki na karcie muzyki także, gdy muzyka nie jest pierwszą kartą (AirPodsy połączone).

---

### Task 1: Pionowy pasek kart i głębia w pionie

**Files:**
- Modify: `CardSlot.qml` (całość — API slotu)
- Modify: `DynamicIsland.qml:676-690` (`cardSizes`, `slotWidth` → `cardGap`, `cardOffsets`), `:1495-1540` (`cardStrip`), sześć `CardSlot { … }` (`musicSlot`, `airpodsSlot`, `discordSlot`, `clockSlot`, `connectivitySlot`, `notificationsSlot`)

**Interfaces:**
- Produces (`DynamicIsland`): `readonly property int cardGap: 24`; `readonly property var cardOffsets` (tablica `y` początku slotu, długość = `cardCount`); `cardStrip.stripOffset: real` (środek aktywnej karty w układzie paska).
- Produces (`CardSlot`): `property int card`, `property real slotY`, `property real slotHeight`, `property real pitch` (odległość „jednej karty” do głębi = `slotHeight + cardGap`), `property real stripOffset`, `property bool depth`, `property bool current`. Usunięte: `slotWidth`.

- [ ] **Step 1: Sonda — zrzuty stanu przed zmianą (odniesienie)**

Kopia projektu do `$SCRATCH/island`, w kopii `expanded` dostaje `|| true`, animacja `stripOffset` `duration: 8000`. Sonda `_probe_strip.qml` (w kopii) instancjonuje wyspę w zwykłym `Item`, po 1 s `stepCard(1)`, zrzuty `grabToImage` w 0, 2, 4, 6 s → `$SCRATCH/before_*.png`. Obejrzeć.

- [ ] **Step 2: `CardSlot.qml`**

`y: slotY`, `height: slotHeight`, `width: parent ? parent.width : 0`, `x: 0`; `distance: Math.min(1, Math.abs(y + height / 2 - stripOffset) / pitch)`. Skala/przygaszenie bez zmian. Komentarz nagłówka: pionowo, slot = wysokość karty.

- [ ] **Step 3: `DynamicIsland.qml` — geometria**

`slotWidth` usunięty; `cardGap: 24` z komentarzem (musi przekraczać przestrzelenie sprężyny); `cardOffsets` = suma narastająca `cardHeights[j] + cardGap`. `cardStrip`: `width: island.width`, `height` = suma, `stripOffset: cardOffsets[currentCard] + cardHeights[currentCard] / 2` (Behavior jak dotąd), `x: 0`, `y: island.height / 2 - stripOffset`. Każdy `CardSlot`: `slotY: root.cardOffsets[card] ?? 0`, `slotHeight: root.cardHeights[card] ?? 0`, `pitch: slotHeight + root.cardGap` zamiast `slotWidth`. Zawartość slotów (`anchors.centerIn`) bez zmian. Komentarz nad `cardStrip` przepisany na pion.

- [ ] **Step 4: Przebieg kontrolny**

Run: `timeout 8 qs -p . --no-color > $SCRATCH/run.log 2>&1; echo $?; grep -aE "WARN|ERROR|error:" $SCRATCH/run.log`
Expected: `124`, tylko znane ostrzeżenia.

- [ ] **Step 5: Sonda — zrzuty po zmianie + Review Focus**

Ta sama sonda co w kroku 1 (skopiowana zmiana do kopii). Klatki przejazdu muzyka → Discord → zegar → łączność → powiadomienia i z powrotem; dodatkowo: zmiana `cardSizes` aktywnej karty (syntetycznie w kopii) i karty nad aktywną, `airPodsShown` przełączone, podgląd okładki przy AirPodsach (`artPreview` → klatka w 0 ms animacji). Expected: aktywna karta wyśrodkowana, sąsiad niewidoczny w spoczynku, przejazd pionowy, lot okładki startuje z jej miejsca.

- [ ] **Step 6: Commit** (tylko po zgodzie użytkownika)

### Task 2: Pionowe kropki stron

**Files:**
- Modify: `DynamicIsland.qml` — sekcja `// ---- kropki: która karta jest aktywna ----` (~`:2077-2100`)

**Interfaces:**
- Consumes: `root.currentCard`, `root.cardCount`, `cardStrip.opacity/visible`.

- [ ] **Step 1: Implementacja**

`Row` → `Column`; `anchors.right: parent.right`, `anchors.rightMargin: 6`, `anchors.verticalCenter: parent.verticalCenter`; kropka: `width: 4`, `height: active ? 10 : 4` (Behavior jak dotąd, jeśli jest).

- [ ] **Step 2: Zrzuty każdej karty**

Sonda z Task 1, klatka spoczynkowa każdej karty (`setCard(i, false)`, zrzut po 600 ms). Expected: kropki nie nachodzą na prawy brzeg treści (przyciski łączności, lista powiadomień, minutniki). Przy kolizji: zgłosić użytkownikowi z obrazkiem, nie przesuwać treści kart na własną rękę.

- [ ] **Step 3: Przebieg kontrolny** (jak Task 1 krok 4)

- [ ] **Step 4: Commit** (tylko po zgodzie użytkownika)

### Task 3: Dokumentacja

**Files:**
- Modify: `CLAUDE.md` (opis karuzeli ~`:139-157`, nakładki ~`:216-219`, kropki `:565`, głębia `:872`), `README.md` (`:51` „/ kliknięciu” — pozostałość po przypinaniu, `:116-119`, `:219`, `:310`, `:340-341`, `:717-719`), komentarze `DynamicIsland.qml:592`, `ConnectivityCard.qml:15`, `WifiPanel.qml:9`.

- [ ] **Step 1:** Opis: pionowa lista, `cardOffsets`, `cardGap` i dlaczego > przestrzelenia; uzasadnienie, czemu nakładka nie jest kartą, przepisane bez `slotWidth` (zmiana geometrii karuzeli i zachowania kółka nad formularzem — zostaje jako powód). Pomiar `cardGap` z Task 1 zapisany w README.
- [ ] **Step 2:** `grep -n slotWidth *.qml *.md` → brak trafień.
- [ ] **Step 3: Commit** (tylko po zgodzie użytkownika)
