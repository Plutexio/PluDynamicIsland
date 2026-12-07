# Pionowa karuzela kart — projekt (krótki)

## Cel

Karty rozwiniętej wyspy przewijają się góra/dół zamiast lewo/prawo.
Preferencja użytkownika co do odczucia przewijania.

## Zakres

- `cardStrip` z poziomego paska staje się kolumną; przesunięcie po `y`.
- Kropki stron w pionie przy prawej krawędzi wyspy.
- Kółko bez zmian: w dół = następna karta (poziomy gest touchpada dalej działa).
- Głębia (`CardSlot`) liczy odległość w pionie.
- Podgląd okładki: punkt startowy dalej jako suma `x`/`y` rodziców — sprawdzić,
  że nadal trafia.

Poza zakresem: geometria wyspy (wizualna / zasięg / zawartość), maska, hover,
nakładki, korektor, mikser, aktualizacje — bez zmian.

## Podejścia

- **A) Stały slot** (wysokość najwyższej karty) — prosta arytmetyka
  (`indeks × slot`), ale przy niskich kartach przejazd przez pustą przerwę.
- **B) Lista** — każda karta ma własną wysokość, stały odstęp między nimi,
  przesunięcie = suma wysokości poprzednich + odstępów. **Wybrane przez
  użytkownika.** Pasek przejeżdża dokładnie tyle, ile trzeba.

## Projekt (B)

- `cardOffsets[i]` = Σ (`cardHeights[j]` + `cardGap`) dla j < i; slot i ma
  `y = cardOffsets[i]`, wysokość `cardHeights[i]`, szerokość = szerokość wyspy
  (karta wyśrodkowana poziomo jak dotąd).
- `stripOffset` = `cardOffsets[currentCard] + cardHeights[currentCard] / 2`
  (środek aktywnej karty), animowany tylko przy `animateCardChange`.
- `cardStrip.y = island.height / 2 − stripOffset` — z ANIMOWANEJ wysokości,
  aktywna karta zostaje na środku przez całe rozciąganie.
- `cardGap` większy niż przestrzelenie sprężyny (~3% wysokości), żeby sąsiad
  nie mignął przy krawędzi w spoczynku.
- Głębia: odległość = |środek slotu − stripOffset| / (wysokość + odstęp),
  przycięta do 1.

## Decyzje własne (do sprawdzenia)

- `cardGap` dobrany doświadczalnie zrzutami (punkt wyjścia: 24 px).
- Kropki: pionowe, 6 px od prawej krawędzi; aktywna wydłużona w pionie.
  Sprawdzić zrzutem, że nie nachodzą na przyciski przy prawym brzegu kart.
