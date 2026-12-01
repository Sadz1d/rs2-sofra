# Sistem preporuke — dokumentacija (Faza 5, koraci 1 i 2)

Hibridni recommender: **sličnost sadržaja** (profil gosta naspram vektora jela) + **popularnost** + **ocjena**, kako je opisano u
odobrenoj prijavi: `score = 0,60 · cos(profil, jelo) + 0,25 · popularnost + 0,15 · normalizovana_ocjena`.

Podjela posla: **Worker** preračunava statistiku jela i parove (noću i na zahtjev); **API** gradi profil gosta, računa score i
poslužuje preporuke (`RecommendationService`). Sve težine su u konfiguraciji (`Recommender__*`), ne u kodu.

## 1. Signali

| Signal | Izvor | Težina u profilu | Napomena |
|---|---|---|---|
| Narudžba | `Orders` / `OrderItems` | **3,0** | Samo `Completed` narudžbe gosta. Najjači signal. |
| Omiljeno | `Favorites` | **2,0** | Stanje (trenutno omiljeno). |
| Recenzija | `Reviews` | **ocjena − 3** | 5★ = +2, 3★ = 0, 1★ = −2: niska ocjena udaljava profil od sličnih jela. |
| Pregled jela | `UserInteractions` (`View`) | **0,5** | Detalj jela otvoren u mobilnoj. |
| Pretraga | `UserInteractions` (`Search`) | **0,5** po pogođenoj dimenziji | Vidi „Pretraga“ ispod. |

Redoslijed važnosti je narudžba > omiljeno > pregled = pretraga, kako traži prijava. `RecommendationShown/Clicked` se bilježe
radi statistike učinka (CTR) i **ne ulaze** u profil.

### Bilježenje interakcija
- `POST /api/interactions` (samo uloga **Gost**), tijelo `{ "type": 0..4, "menuItemId": int?, "searchTerm": string? }`.
  `type`: `0 View`, `1 Search`, `2 Favorite`, `3 RecommendationShown`, `4 RecommendationClicked`.
- Pravila (FluentValidation): `Search` traži `searchTerm` 2–100 znakova i **ne smije** imati `menuItemId`; ostali tipovi traže
  `menuItemId`, a `searchTerm` je zabranjen.
- **Privatnost:** upisuje se samo `UserId` (iz JWT-a, nikad iz zahtjeva), tip, `MenuItemId` ili tekst upita i vrijeme.
- **Ne blokira korisnika:** endpoint odmah vraća `202`. Interakcija ide u ograničen red u memoriji (`InteractionRecorder`, kapacitet
  10 000), a pozadinski `InteractionWriterHostedService` je upisuje u serijama do 100. Ako serija padne (npr. nepostojeće jelo krši
  FK), upisuju se pojedinačno, a neupisive se odbacuju uz upozorenje u logu. Cijena: interakcije u redu se gube ako API padne
  prije upisa — prihvatljivo za signal.
- Mobilna šalje: otvaranje detalja (`View`), pretragu menija (nakon pauze u kucanju, ≥ 2 znaka), dodavanje u omiljena (`Favorite`),
  **prikaz kartice preporuke** (`RecommendationShown`, jednom po jelu za svako učitavanje liste, kad se kartica stvarno izgradi) i
  **klik** na preporuku (`RecommendationClicked`). Poziv je „baci i zaboravi“.

## 2. MenuItemStats (po jelu, jedan red po neobrisanom jelu) — Worker

| Polje | Značenje |
|---|---|
| `OrdersTotal` | Broj **narudžbi** (ne komada) koje sadrže jelo, bez otkazanih. |
| `OrdersLast30Days` | Isto, narudžbe kreirane u zadnjih 30 dana. |
| `OrdersLast7Days` | Isto, zadnjih 7 dana (sekcija „Popularno ove sedmice“). |
| `ViewCount`, `FavoriteCount` | Broj `View` interakcija / broj gostiju kojima je jelo omiljeno (informativno). |
| `AvgRating` | Prosjek ocjena (1–5), `null` bez recenzija. |
| `AvgRatingNormalized` | `(AvgRating − 1) / 4` → 0–1 (bez recenzija 0). |
| `PopularityScore` | Popularnost 0–1 (formula ispod). |
| `FeatureVectorJson` | `{categoryId, dietaryTagIds, priceTier, servingPeriods}` — osnova sličnosti jela. |
| `ComputedAt` | Kad je red zadnji put izračunat. |

### Popularnost (kako u prijavi)
```
PopularityScore = (n − min) / (max − min)       n = OrdersLast30Days jela; min/max po svim jelima; 0 ako je max = min
```
> **Izmjena u odnosu na korak 1:** korak 1 je koristio složenu logaritamsku mješavinu četiri brojača. Prijava navodi
> „popularnost (min-max normalizovan broj narudžbi u 30 dana)“, pa je formula svedena na to. Pregledi i omiljena sada djeluju
> kroz **profil gosta**, a ne kroz globalnu popularnost.

### Vektor jela
Rijedak vektor u zajedničkom prostoru s prefiksima grupa: `c:<kategorija>` (one-hot), `t:<oznaka>` (prehrambene oznake),
`p:<0|1|2>` (cjenovni razred: nisko/srednje/visoko prema **tercilima cijena** na meniju), `s:<1|2|4>` (period posluživanja:
doručak/ručak/večera). Svaka osobina ima težinu svoje grupe — `Category 1,0`, `Tag 0,6`, `Price 0,3`, `Period 0,2` — pa se vektor
**normalizuje na jediničnu dužinu** (kosinus = skalarni proizvod). Težine grupa postoje jer bi bez njih zajedničke osobine
(period dana i cjenovni razred koje dijele gotovo sva jela) nadjačale kategoriju i kosinus bi bio gotovo isti za sva jela.
Alergeni nisu u vektoru: služe za filtriranje, ne za ukus.

## 3. Profil gosta (API)

```
težina signala  =  težina tipa × 0,5^(starost_u_danima / poluvrijeme)        poluvrijeme = 90 dana (SignalHalfLifeDays)
profil          =  normalizuj( Σ težina signala · vektor jela )
```
- Profil je u istom prostoru osobina kao vektori jela. Koristi se **najnovijih 200 signala** (`MaxProfileSignals`).
- **Vremensko opadanje** je eksponencijalno: signal star jedno poluvrijeme vrijedi upola, dva — četvrtinu.
- **Pretraga:** pojam se bez dijakritika (ć→c, đ→d) preslikava na kategorije i oznake čije ime sadrži pojam te na kategorije jela
  koja pojam imaju u nazivu; svaka pogođena dimenzija dobija `0,5 ·` opadanje `·` težinu svoje grupe. *Ograničenje:* nema
  stemminga („ribe“ ne pogađa „riblja“).
- **Hladni start:** gost s manje od 3 signala (`ColdStartMinSignals`) nema profil.
- Jela naručena u posljednjih 24 h (`RecentOrderExclusionHours`) se ne preporučuju; nedostupna i obrisana jela se nikad ne vraćaju
  (provjera pri svakom zahtjevu, ne iz keša).

## 4. Score

```
score = 0,60 · cos(profil, jelo)  +  0,25 · popularnost  +  0,15 · normalizovana_ocjena        (WeightCosine / WeightPopularity / WeightRating)
```
**Hladni start** (nema profila): `score = (0,25 · popularnost + 0,15 · ocjena) / 0,40` — isti odnos težina, skaliran na zbir 1.
Odgovor ima `isColdStart = true`, a objašnjenje je uvijek **„Popularno kod gostiju“**.

## 5. Raznolikost

Lista (sortirana po score-u) se slaže u uzastopne **prozore od 6** (`DiversityWindow`); u jednom prozoru nijedna kategorija nema
više od **2** jela (`MaxPerCategory`, „najviše dva od šest“ iz prijave). Jela koja ne stanu u prozor čekaju sljedeći, redom po
score-u. Ako preostala jela dolaze iz premalo kategorija da bi se prozor popunio bez prekoračenja, prozor se dopunjava najboljim
preostalim — bolje manje raznolika nego kraća lista. Redoslijed unutar prozora je po score-u. Strogi prozor je izabran umjesto
„blage kazne“ jer je predvidljiv i objašnjiv, a primjenjuje se pri posluživanju, pa keširana lista ostaje valjana kad se jelo
učini nedostupnim.

## 6. Objašnjenja

Razlog se bira iz **najvećeg doprinosa score-u** među: kategorija, oznaka, popularnost, ocjena (cijena i period dana su dio
kosinusa, ali nisu razlog koji se gostu lijepo kaže):

| Najjači doprinos | Tekst |
|---|---|
| hladni start / popularnost | „Popularno kod gostiju“ |
| ocjena | „Visoko ocijenjeno – gosti ga ocjenjuju s 4,0 ★“ |
| kategorija, a gost je ocijenio 4–5★ sličnije jelo (kosinus ≥ 0,6) | „Slično jelu *X* koje ste ocijenili sa 5★“ |
| kategorija, a slično je omiljeno jelo (kosinus ≥ 0,6) | „Slično vašim omiljenim jelima“ |
| kategorija | „Jer često naručujete jela iz kategorije *K*“ |
| oznaka | „Odgovara vašim oznakama: *vegetarijansko*“ |
| samo cijena/period | „Jer ste naručivali slična jela“ |

Oznaka se navodi samo ako je **izdvajajuća**: ako je ima više od 40 % jela (`TagReasonMaxShare`), ne razlikuje preporučeno jelo od
ostalih (u seedu je „Bez glutena“ na 26 od 48 jela) pa se bira sljedeći najjači doprinos.

## 7. „Često se naručuje uz“ (MenuItemPair)

Par `(A, B)` ima `A < B` (CHECK `CK_MenuItemPairs_Order`, unique indeks).
```
PairCount = broj narudžbi (bez otkazanih) koje sadrže i A i B
Strength  = PairCount / sqrt(OrdersTotal(A) · OrdersTotal(B))            (kosinusna mjera, 0–1)
Relevantnost = Strength · PairCount / (PairCount + 5)                    (PairSupportPrior = 5)
```
Sama `Strength` je visoka i za rijetka jela (3 zajedničke narudžbe od 4 i 5), pa se množi faktorom podrške
`PairCount / (PairCount + prior)`: 2 zajedničke narudžbe vrijede 29 % jačine, 15 — 75 %. Parovi s `PairCount < 2`
(`MinPairCount`) se ne upisuju. Vraća se 3 najrelevantnija dostupna jela (`PairsPerItem`).

## 8. Keširanje i invalidacija

`IMemoryCache`, dva sloja:
- **Model** (vektori, statistika, parovi; 60 min, `ModelCacheMinutes`) — zajednički za sve goste.
- **Lista po korisniku** (rangirana, s objašnjenjima; 10 min, `ProfileCacheMinutes`).

Invalidacija pri promjeni (ne čeka se istek): nova narudžba, promjena statusa narudžbe, recenzija (nova/izmjena/brisanje), omiljeno
(dodavanje/uklanjanje) i interakcije `View`/`Search`/`Favorite` brišu listu **tog korisnika**. Kad Worker završi preračun, objavi
`recommender.recalculated` (RabbitMQ), a API ga konzumira i **odbacuje model i sve liste** (`RecommendationCache.InvalidateAll` mijenja
verziju ključeva). Istek je rezervna sigurnost ako poruka ne stigne.

## 9. Endpointi

| Metoda | Ruta | Uloga | Opis |
|---|---|---|---|
| GET | `/api/recommendations?page&pageSize` | Gost | Personalizovane preporuke (paginirano, `pageSize` ≤ 100); svaka stavka ima podatke kartice jela, `reason`, `reasonType`, `score`, `isColdStart` |
| GET | `/api/menu-items/popular?count` | prijavljen | „Popularno ove sedmice“: najnaručivanija dostupna jela u 7 dana (`count` 1–20), sa `orders` i `rank` |
| GET | `/api/menu-items/{id}/pairs` | prijavljen | „Često se naručuje uz“: jela s `pairCount`, `strength`, `relevance`, `reason` |
| GET | `/api/admin/recommender/profile/{userId}` | Admin | Dijagnostika: broj signala po vrsti i osam najjačih osobina profila |
| POST | `/api/admin/recommender/recalculate` | Admin | Objavljuje zahtjev za preračun (202) |
| GET | `/api/admin/recommender/status` | Admin | `lastComputedAt`, `itemsWithStats`, `pairs` |

## 10. Preračun (RecommenderRecalculate)

```
 noćni IHostedService (API, 03:00 UTC)  ─┐
 prvo pokretanje bez podataka (Startup)  ├─► RabbitMQ  sofra.events / recommender.recalculate ─► Worker (RecommenderCalculator)
 POST /api/admin/recommender/recalculate ─┘                                                         │
                                       API: odbacuje keš  ◄── recommender.recalculated  ◄──────────┘ upis MenuItemStats / MenuItemPairs
```
- API samo **objavljuje** zahtjev; preračun radi Worker, agregacijom **u bazi** (SQL). Upis je jedna transakcija: statistika se
  upsert-uje po `MenuItemId`, stari parovi se brišu, novi upisuju. Preklopljena pokretanja serijalizuje `sp_getapplock`.
- **Idempotentnost:** rezultat zavisi samo od podataka (osim `ComputedAt`); ponovljena isporuka samo ponovo izračuna isto.
- Migracija `AddOrdersLast7Days` briše stare `MenuItemStats` i `MenuItemPairs` (izvedeni podaci u starom obliku vektora); prazna
  `MenuItemStats` pri startu okida preračun, pa se podaci sami obnove.
- Log (Worker): `Preračun preporuka završen: {Items} jela, {Pairs} parova (prag N), zamijenjeno {Replaced} starih parova, trajanje {ms} ms.`

## 11. Seed (dovoljno signala za demo)
~300 narudžbi na 16 gostiju (90 dana), ~500 interakcija, 150 recenzija. Jela imaju Zipf popularnost unutar kategorije, a svako
jelo ima karakteristično „prateće“ jelo iz komplementarne kategorije, pa se isti parovi ponavljaju; jelo se ne ponavlja u istoj narudžbi.

## 12. Poznata ograničenja
- **Novo jelo** nema `MenuItemStats` red do sljedećeg preračuna (noćni ili ručni), pa se do tada ne preporučuje.
- Pretraga se preslikava na dimenzije po podudaranju teksta, bez stemminga i sinonima.
- Interakcije u memorijskom redu se gube ako API padne prije upisa.
