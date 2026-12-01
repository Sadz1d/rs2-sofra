# Sistem preporuke — podaci i preračun (Faza 5, korak 1)

Ovaj dokument opisuje šta je implementirano u koraku 1: **bilježenje signala** i **preračun statistike**. Same preporuke
(profil gosta, score, raznolikost, hladni start, objašnjenja) dolaze u koraku 2 i dopisuju se ovdje.

## 1. Signali

| Signal | Izvor | Napomena |
|---|---|---|
| Narudžbe | `Orders` / `OrderItems` | Najjači signal; **nisu** duplirane kao interakcije. Računaju se sve osim `Cancelled` (i soft-obrisanih). |
| Omiljena | `Favorites` | Stanje (trenutno omiljeno), ne događaj. |
| Recenzije | `Reviews` | Ocjena 1–5 po jelu. |
| Pregled jela, pretraga, prikaz/klik preporuke | `UserInteractions` | Bilježi mobilna aplikacija preko `POST /api/interactions`. |

### Bilježenje interakcija
- `POST /api/interactions` (samo uloga **Gost**), tijelo `{ "type": 0..4, "menuItemId": int?, "searchTerm": string? }`.
  `type`: `0 View`, `1 Search`, `2 Favorite`, `3 RecommendationShown`, `4 RecommendationClicked`.
- Pravila (FluentValidation): `Search` traži `searchTerm` 2–100 znakova i **ne smije** imati `menuItemId`; ostali tipovi traže
  `menuItemId`, a `searchTerm` je zabranjen.
- **Privatnost:** upisuje se samo `UserId` (iz JWT-a, nikad iz zahtjeva), tip, `MenuItemId` ili tekst upita i vrijeme.
- **Ne blokira korisnika:** endpoint odmah vraća `202`. Interakcija ide u ograničen red u memoriji (`InteractionRecorder`, kapacitet
  10 000), a pozadinski `InteractionWriterHostedService` je upisuje u serijama do 100. Ako serija padne (npr. nepostojeće jelo krši
  FK), upisuju se pojedinačno, a neupisive se odbacuju uz upozorenje u logu. Pad upisa nikad ne dolazi do korisnika. Cijena:
  interakcije u redu se gube ako API padne prije upisa — prihvatljivo za signal.
- Mobilna šalje: otvaranje detalja jela (`View`, jednom po otvaranju), pretragu menija (`Search`, nakon pauze u kucanju, tekst ≥ 2
  znaka) i dodavanje u omiljena (`Favorite`, ne i uklanjanje). Poziv je „baci i zaboravi“ (greška se samo loguje).
  `RecommendationShown/Clicked` šalje mobilna u koraku 2.

## 2. MenuItemStats (po jelu, jedan red po neobrisanom jelu)

| Polje | Značenje |
|---|---|
| `OrdersTotal` | Broj **narudžbi** (ne komada) koje sadrže jelo, bez otkazanih. |
| `OrdersLast30Days` | Isto, samo narudžbe kreirane u zadnjih 30 dana. |
| `ViewCount` | Broj interakcija tipa `View` za jelo. |
| `FavoriteCount` | Broj gostiju koji jelo trenutno imaju u omiljenima. |
| `AvgRating` | Prosjek ocjena recenzija (1–5), `null` bez recenzija. |
| `AvgRatingNormalized` | `(AvgRating − 1) / 4` → 0–1 (bez recenzija 0). |
| `PopularityScore` | Izvedena popularnost 0–1 (formula ispod). |
| `FeatureVectorJson` | `{categoryId, dietaryTagIds, allergenIds, servingPeriods, priceNormalized}`; osnova za sličnost jela u koraku 2. `priceNormalized` je min–max cijena među jelima. |
| `ComputedAt` | Kad je red zadnji put izračunat. |

### Popularnost
Svaki od četiri brojača se normalizuje logaritamski prema najvećoj vrijednosti među svim jelima:

```
norm(x, max) = ln(1 + x) / ln(1 + max)          (0 ako je max = 0)

PopularityScore = 0.40 · norm(OrdersLast30Days)
                + 0.20 · norm(OrdersTotal)
                + 0.20 · norm(ViewCount)
                + 0.20 · norm(FavoriteCount)
```
Težine daju prednost nedavnoj potražnji; ukupna potražnja, pregledi i omiljena daju stabilnost i signal za jela koja se otvaraju,
ali se još ne naručuju. Logaritam sprečava da jedno ekstremno jelo „spljošti“ ostala na skali. Težine su konstante u
`RecommenderCalculator`; zbir je 1, pa je rezultat u [0, 1].

## 3. MenuItemPair (co-occurrence)

Par `(A, B)` uvijek ima `A < B` (CHECK constraint `CK_MenuItemPairs_Order`, unique indeks na paru).

```
PairCount = broj narudžbi (bez otkazanih) u kojima se pojavljuju i A i B (jelo se u narudžbi broji jednom)
Strength  = PairCount / sqrt(OrdersTotal(A) · OrdersTotal(B))        (kosinusna mjera, 0–1)
```
Parovi s `PairCount < MinPairCount` (`Recommender__MinPairCount`, zadano 2) se ne upisuju — jedna slučajna zajednička narudžba je šum.
Pažnja za korak 2: kosinus je visok i za rijetka jela s malo narudžbi (npr. 3 zajedničke od 4 i 5), pa treba kombinovati s `PairCount`.

## 4. Preračun (RecommenderRecalculate)

```
 noćni IHostedService (API, 03:00 UTC)  ─┐
 prvo pokretanje bez podataka (Startup)  ├─► RabbitMQ  sofra.events / recommender.recalculate ─► Worker (RecommenderCalculator)
 POST /api/admin/recommender/recalculate ─┘                                                         │
 GET  /api/admin/recommender/status  ◄── MenuItemStats / MenuItemPairs  ◄────────────────────────┘
```
- API samo **objavljuje** `RecommenderRecalculateEvent` (`Trigger`: `Scheduled` / `Startup` / `Manual`); preračun radi Worker.
  `Recommender__RecalculateAtUtc` (HH:mm, UTC) određuje noćno vrijeme. Pri prvom pokretanju, ako je `MenuItemStats` prazna, API 30 s
  poslije starta objavljuje jedan zahtjev (da Worker podigne svoj red), da demo ne mora čekati noć.
- Admin endpoint odgovara `202 { eventId, requestedAt }`; `GET .../status` vraća `{ lastComputedAt, itemsWithStats, pairs }`.
- Worker agregira **u bazi** (SQL): jedan upit po signalu i jedan za parove; u memoriji ostaje po jedan red po jelu/paru.
- **Idempotentnost:** rezultat zavisi samo od podataka (osim `ComputedAt`). Upis je jedna transakcija: statistika se upsert-uje po
  `MenuItemId`, stari parovi se brišu, novi upisuju. Preklopljena pokretanja serijalizuje `sp_getapplock` (transakcijski), pa
  nema parcijalnog rezultata ni sudara na unique ključevima. Ponovljena isporuka iste poruke samo ponovo izračuna isti rezultat.
  Provjereno: dva uzastopna preračuna daju identičan `CHECKSUM_AGG` nad svim kolonama.
- Log (Worker): `Preračun preporuka završen: {Items} jela, {Pairs} parova (prag N), zamijenjeno {Replaced} starih parova, trajanje {ms} ms.`

## 5. Seed (dovoljno signala za demo)
~300 narudžbi raspoređenih na 16 gostiju (90 dana, ~85 % završenih), ~500 interakcija (pregledi, pretrage, omiljena, prikazi/klikovi
preporuka), 150 recenzija. Jela imaju Zipf popularnost unutar kategorije, a svako jelo ima karakteristično „prateće“ jelo iz
komplementarne kategorije (ćevapi uz ayran…), pa se isti parovi ponavljaju kroz narudžbe; jelo se ne ponavlja u istoj narudžbi.
