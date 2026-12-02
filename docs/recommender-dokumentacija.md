# Sistem preporuke — dokumentacija

Sofra gostu na početnom ekranu mobilne aplikacije prikazuje **„Preporučeno za vas“**: jela koja mu se najvjerovatnije sviđaju, uz
kratko objašnjenje zašto. Uz to postoje sekcija **„Popularno ove sedmice“** i, na detalju jela, **„Često se naručuje uz“**.
Uspješnost preporuka mjeri se na ekranu **Statistika** desktop aplikacije.

Ovaj dokument opisuje šta sistem bilježi, kako računa preporuke i kako mjeri svoj učinak. Svi brojevi (težine, trajanja, pragovi)
su konfigurabilni preko okolinskih varijabli `Recommender__*`; ovdje su navedene zadane vrijednosti.

## 1. Pregled

Preporuka je **hibridna**: kombinuje sličnost jela s ukusom gosta, popularnost jela i prosječnu ocjenu, kako je odobreno u prijavi.

```
score = 0,60 · sličnost(profil gosta, jelo) + 0,25 · popularnost + 0,15 · normalizovana ocjena
```

Posao je podijeljen na dva dijela:

| Dio | Šta radi | Kada |
|---|---|---|
| **Worker** (pomoćni servis, zaseban kontejner) | Preračunava statistiku jela i parove jela koja se naručuju zajedno | Svake noći u 03:00 (UTC), na zahtjev administratora i pri prvom pokretanju bez podataka |
| **API** | Gradi profil gosta, računa score, slaže listu i poslužuje je mobilnoj aplikaciji; računa mjere uspješnosti | Pri svakom zahtjevu (rezultat se kratko pamti, vidi poglavlje 9) |

## 2. Šta se bilježi (signali) i s kojom težinom

Profil gosta se gradi iz pet vrsta signala. Što je signal jači pokazatelj ukusa, to ima veću težinu:

| Signal | Odakle dolazi | Težina | Napomena |
|---|---|---|---|
| Narudžba | Završene narudžbe gosta | **3,0** | Najjači signal: gost je jelo stvarno naručio i platio. |
| Omiljeno | Jela koja gost trenutno ima označena srcem | **2,0** | |
| Recenzija | Ocjena koju je gost dao jelu | **ocjena − 3** | 5★ → +2, 4★ → +1, 3★ → 0, 2★ → −1, 1★ → −2. Loša ocjena udaljava profil od sličnih jela. |
| Pregled jela | Gost je otvorio detalje jela | **0,5** | |
| Pretraga | Pojam koji je gost tražio u meniju | **0,5** po pogođenoj kategoriji ili oznaci | Vidi „Pretraga“ ispod. |

Redoslijed važnosti je: narudžba > omiljeno > pregled = pretraga, kako zahtijeva prijava.

Dodatno se bilježe **prikaz preporuke** (kartica preporuke se pojavila gostu) i **klik na preporuku**. Oni **ne ulaze u profil**;
služe isključivo za mjerenje uspješnosti (poglavlje 10).

**Pretraga.** Pojam se uspoređuje bez dijakritika („cevapi“ pogađa „Ćevapi“) s nazivima kategorija i prehrambenih oznaka te s
nazivima jela; pogođene kategorije i oznake dobijaju težinu pretrage. Ograničenje: nema svođenja na osnovni oblik riječi („ribe“
ne pogađa „riblja“).

**Kako se bilježi.** Mobilna aplikacija šalje događaj serveru i **ne čeka odgovor**: server ga odmah potvrdi, a upisuje u bazu u
pozadini u serijama. Zbog toga bilježenje nikad ne usporava aplikaciju niti smeta gostu ako ne uspije. Cijena tog izbora: ako server
padne u trenutku dok događaji čekaju na upis, ti događaji se gube — za signal koji služi statistici to je prihvatljivo.

## 3. Profil gosta

Svako jelo je opisano **vektorom osobina**: kategorija, prehrambene oznake (vegetarijansko, bez glutena…), cjenovni razred (nisko,
srednje, visoko — prema tercilima cijena na meniju) i period posluživanja (doručak, ručak, večera). Osobine nemaju istu važnost:
kategorija ima težinu 1,0, oznaka 0,6, cijena 0,3, period dana 0,2. Bez toga bi osobine koje dijele gotovo sva jela (period dana,
cjenovni razred) nadjačale kategoriju i sva jela bi izgledala jednako slična.

**Profil gosta** je zbir vektora jela s kojima je imao interakciju, pomnoženih težinom signala i **vremenskim opadanjem**:

```
težina signala = težina vrste signala × 0,5 ^ (starost signala u danima / 90)
```

Signal star 90 dana vrijedi upola manje od današnjeg, star 180 dana četvrtinu. Tako se profil prilagođava promjeni ukusa. Koristi se
najnovijih 200 signala. Profil se na kraju svodi na jediničnu dužinu, da bi sličnost bila uporediva među gostima.

**Sličnost** profila i jela je kosinusna sličnost: 1 znači potpuno isti ukus, 0 nikakvo poklapanje.

## 4. Score i hladni start

Za svako jelo: `score = 0,60 · sličnost + 0,25 · popularnost + 0,15 · normalizovana ocjena`, gdje su:

- **popularnost** (0–1) = `(n − min) / (max − min)`, gdje je *n* broj narudžbi koje sadrže jelo u zadnjih 30 dana, a *min* i *max* najmanji i najveći
  broj među svim jelima (ako su svi isti, popularnost je 0). Računa se u Workeru jednom noću;
- **normalizovana ocjena** (0–1) = `(prosječna ocjena − 1) / 4`; jelo bez recenzija ima 0.

Iz liste se uklanjaju jela koja nisu dostupna ili su obrisana (provjera pri svakom zahtjevu) te jela koja je gost naručio u
posljednja 24 sata.

**Hladni start.** Gost koji ima manje od 3 signala još nema profil, pa sličnost nema smisla. Tada se preporučuju popularna i dobro
ocijenjena jela, a score je `(0,25 · popularnost + 0,15 · ocjena) / 0,40` (isti odnos težina, svedeno na zbir 1). Takve preporuke su
izričito označene i uvijek nose objašnjenje **„Popularno kod gostiju“**.

## 5. Raznolikost

Bez ograničenja bi vrh liste mogla popuniti jela jedne kategorije (npr. pet pića). Zato se lista slaže u uzastopne **prozore od 6
jela**, a u jednom prozoru nijedna kategorija nema **više od 2 jela** (kako stoji u prijavi: „najviše dva od šest“). Jela koja ne stanu u
prozor čekaju sljedeći, redom po score-u. Ako je preostalo premalo kategorija da se prozor popuni bez prekoračenja, popunjava se
najboljim preostalim jelima — bolje je dati manje raznoliku nego kraću listu. Ovo pravilo je strogo umjesto „blage kazne“ jer je
predvidljivo i lako objašnjivo.

## 6. Objašnjenja

Svaka preporuka ima kratko objašnjenje na bosanskom, izvedeno iz onoga što je **najviše doprinijelo score-u**:

| Najjači doprinos | Objašnjenje |
|---|---|
| Hladni start ili popularnost | „Popularno kod gostiju“ |
| Ocjena | „Visoko ocijenjeno – gosti ga ocjenjuju s 4,0 ★“ |
| Kategorija, a gost je visoko ocijenio sličnije jelo | „Slično jelu *X* koje ste ocijenili sa 5★“ |
| Kategorija, a slično je jelo koje gost ima u omiljenima | „Slično vašim omiljenim jelima“ |
| Kategorija | „Jer često naručujete jela iz kategorije *K*“ |
| Prehrambena oznaka | „Odgovara vašim oznakama: *vegetarijansko*“ |
| Samo cijena i period dana | „Jer ste naručivali slična jela“ |

Prehrambena oznaka se navodi samo ako **razlikuje** jelo od ostalih: ako je ima više od 40 % jela, ne govori ništa (u testnim podacima
je „Bez glutena“ na 26 od 48 jela), pa se bira sljedeći najjači razlog. „Sličnim“ se smatra jelo čija je sličnost najmanje 0,6.

## 7. „Popularno ove sedmice“ i „Često se naručuje uz“

**Popularno ove sedmice** su dostupna jela s najviše narudžbi u zadnjih 7 dana (prvih 5, s rednim brojem i brojem narudžbi).

**Često se naručuje uz.** Za svaki par jela koja se pojavljuju u istoj narudžbi Worker računa:

```
broj zajedničkih narudžbi = u koliko se narudžbi pojavljuju i A i B
jačina veze = broj zajedničkih / √(narudžbi s A · narudžbi s B)                 (0 do 1)
relevantnost = jačina veze · broj zajedničkih / (broj zajedničkih + 5)
```

Sama jačina veze je visoka i za rijetka jela (3 zajedničke narudžbe od 4 i 5 daju gotovo 1), što bi dalo varljive parove. Zato se množi
faktorom podrške `n / (n + 5)`: 2 zajedničke narudžbe vrijede 29 % jačine, 15 zajedničkih 75 %. Parovi s manje od 2 zajedničke narudžbe
se uopće ne pamte. Uz jelo se prikazuju 3 najrelevantnija dostupna jela.

## 8. Noćni preračun: tok kroz RabbitMQ i Worker

Teški dio posla (brojanje narudžbi, parovi) radi **Worker**, a ne API, da gosti ne osjete opterećenje.

```
 API (raspored, 03:00 UTC) ─┐
 API (prvo pokretanje bez   ├─► RabbitMQ: zahtjev za preračun ─► Worker:
       podataka)            │                                    1. izbroji narudžbe, ocjene, pregledi, omiljena po jelu
 Administrator (ručno)     ─┘                                    2. izračuna popularnost, vektore jela i parove
                                                                 3. upiše rezultat u jednoj transakciji
 API: odbaci keš preporuka ◄── RabbitMQ: „preračun završen“ ◄────┘
```

- API samo **objavljuje poruku**; Worker je preuzima, računa i sprema `MenuItemStats` (statistika po jelu) i `MenuItemPair` (parovi).
- **Idempotentnost:** rezultat zavisi samo od podataka u bazi, pa ponovljena ili duplirana poruka daje isti rezultat. Istovremeni
  preračuni se serijalizuju zaključavanjem u bazi, pa nema polovičnih rezultata.
- **Otpornost:** ako obrada poruke ne uspije, Worker pokušava ponovo s razmakom 1, 2, 4 i 8 sekundi, a zatim poruku šalje u red
  neuspjelih (dead-letter); greška se uvijek zapisuje u log.
- Po završetku Worker objavljuje poruku „preračun završen“, a API na nju odbacuje keš (poglavlje 9).
- Log Workera bilježi broj jela, broj parova i trajanje preračuna.
- Administrator preračun može pokrenuti ručno: na ekranu **Statistika → Uspješnost preporuka → Model preporuka** (dugme „Pokreni preračun“, uz potvrdu) ili preko `POST /api/admin/recommender/recalculate`. Ista kartica prikazuje vrijeme zadnjeg preračuna te broj jela i parova (`GET /api/admin/recommender/status`).

## 9. Keširanje i invalidacija

Računanje preporuka je skupo, a gost ih traži pri svakom otvaranju početne, pa se pamte u memoriji servera u dva sloja:

- **model** (vektori jela, statistika, parovi) — isti za sve goste, 60 minuta;
- **lista preporuka po gostu** (već poredana, s objašnjenjima) — 10 minuta.

Da gost ne gleda zastarjele preporuke, lista **tog gosta** se odmah odbacuje kad se desi nešto što mijenja njegov profil: nova narudžba
ili promjena njenog statusa, recenzija (nova, izmjenjena, obrisana), dodavanje ili uklanjanje omiljenog te pregled ili pretraga.
Kad Worker završi preračun, odbacuju se **model i sve liste**. Trajanje u kešu je samo rezervna sigurnost.

Dostupnost jela se provjerava **pri svakom zahtjevu**, a ne iz keša: jelo koje je upravo postalo nedostupno ne smije se preporučiti
ni dok lista još važi.

## 10. Mjere uspješnosti

Ekran **Statistika** (samo Administrator) ima sekciju „Uspješnost preporuka“ koja koristi isti raspon datuma kao ostali grafovi.
Sve vrijednosti su **izračunate iz stvarnih zapisa**, nijedna nije procijenjena.

### 10.1 CTR preporuka
```
CTR = broj klikova na preporuke / broj prikaza preporuka
```
- **Prikaz** se bilježi kad se kartica preporuke prvi put pojavi na ekranu (jednom po jelu za svako učitavanje liste).
- **Klik** se bilježi kad gost otvori preporučeno jelo.
- Prikazuje se ukupno za period, **kroz vrijeme** (po danima ili mjesecima) i **po jelu**. Tabela jela pokazuje prikaze, klikove i CTR,
  ima pretragu po nazivu i sortiranje, a filter „Samo jela bez klikova“ izdvaja jela koja se preporučuju, a gosti ih ne otvaraju.

### 10.2 Udio narudžbi s preporučenim jelom
Mjera iz prijave: koliko posto narudžbi sadrži jelo koje je tom gostu **prikazano kao preporuka prije narudžbe**.

```
udio = narudžbe s bar jednim jelom koje je istom gostu prikazano kao preporuka u 7 dana prije narudžbe / sve neotkazane narudžbe u periodu
```

Narudžba se broji ako istom gostu postoji zapis o prikazu preporuke za neko jelo iz te narudžbe, nastao **prije** narudžbe, a ne
ranije od 7 dana (`Recommender__AttributionWindowDays`). Otkazane narudžbe se ne uzimaju u obzir. Račun radi baza u jednom upitu.

*Šta mjera govori, a šta ne.* Ona pokazuje **izloženost**: gost je jelo vidio kao preporuku prije nego što ga je naručio. Ne dokazuje da je
preporuka uzrok narudžbe — gost je jelo možda ionako namjeravao naručiti. Zato se prati uz CTR, koji pokazuje stvarnu reakciju.

### 10.3 Rezultati na testnim podacima
Brojevi ispod dolaze iz **sintetičkih seed podataka**, ne iz stvarnog rada restorana. Seed sadrži 60 posjeta početnoj s po 5
prikazanih preporuka (klik s vjerovatnoćom ~22 %), te prikaze koji prethode dijelu završenih narudžbi (~20 %). Za period
1.9.–2.12.2026. na svježe napunjenoj bazi API vraća:

| Mjera | Vrijednost |
|---|---|
| Prikazi preporuka | 345 |
| Klikovi | 91 |
| CTR | 26,4 % |
| Neotkazane narudžbe | 256 |
| Narudžbe s preporučenim jelom | 63 (24,6 %) |

Isti brojevi dobijeni su i nezavisnim SQL upitom nad bazom (klikova bez prethodnog prikaza nema). Svrha im je pokazati da mjerenje
radi; u seedu je dio prikaza namjerno vezan uz narudžbe, a dio se poklapa slučajno jer je gostiju i jela malo, pa udio narudžbi
ne govori o stvarnom učinku preporuka.

### 10.4 Ostale statistike i izvještaji na desktopu
Ekran **Statistika** pored uspješnosti preporuka prikazuje promet po danima ili mjesecima, narudžbe po statusu, prosječnu vrijednost
narudžbe, najprodavanija jela, popunjenost po zonama, prosječnu ocjenu, **prometne sate** (narudžbe po satu dana, lokalno vrijeme
restorana) i **učinak konobara** (broj narudžbi, promet i prosječna ocjena usluge). Modul **Izvještaji** generira tri PDF-a na serveru:
promet (po danima, kategorijama jela, načinu plaćanja i konobaru), stanje zaliha (trenutno stanje i vrijednost, artikli ispod minimuma,
kretanje u periodu) i rezervacije (statusi, zauzetost po zonama, odbijeni zahtjevi s razlozima).

## 11. Privatnost

- **Bilježi se:** koji je gost (identitet se uzima iz prijave, nikad iz zahtjeva), vrsta događaja, jelo ili tekst pretrage i vrijeme.
- **Ne bilježi se** (u zapisima o interakcijama): lokacija, uređaj, IP adresa niti bilo šta o ponašanju gosta izvan aplikacije.
  Tekst pretrage je jedini slobodan tekst koji se čuva.
- Podaci služe samo preporukama i statistici restorana. Statistiku vidi samo Administrator, i to **zbirno** (prikazi, klikovi i CTR po
  jelu i danu); pojedinačna historija gosta se ne prikazuje. Dijagnostika profila (`GET /api/admin/recommender/profile/{userId}`)
  dostupna je samo Administratoru i služi provjeri rada sistema.

## 12. Poznata ograničenja
- **Novo jelo** nema statistiku do sljedećeg preračuna (noćnog ili ručnog), pa se do tada ne preporučuje.
- Pretraga se preslikava na kategorije i oznake podudaranjem teksta, bez svođenja na osnovni oblik riječi i bez sinonima.
- Događaji koji čekaju na upis se gube ako server padne prije upisa.
- Udio narudžbi s preporučenim jelom mjeri izloženost, ne uzročnost (poglavlje 10.2).

## 13. Endpointi

| Metoda | Ruta | Uloga | Opis |
|---|---|---|---|
| GET | `/api/recommendations?page&pageSize` | Gost | Personalizovane preporuke s objašnjenjem (paginirano, najviše 100 po stranici) |
| GET | `/api/menu-items/popular?count` | prijavljen | Popularno ove sedmice (1–20 jela) |
| GET | `/api/menu-items/{id}/pairs` | prijavljen | Često se naručuje uz |
| POST | `/api/interactions` | Gost | Bilježenje pregleda, pretrage, omiljenog, prikaza i klika (odgovara odmah) |
| GET | `/api/statistics/peak-hours?dateFrom&dateTo` | Admin | Narudžbe i promet po satu dana |
| GET | `/api/statistics/waiters?dateFrom&dateTo` | Admin | Promet i prosječna ocjena usluge po konobaru |
| GET | `/api/reports/revenue`, `/api/reports/inventory`, `/api/reports/reservations` (`dateFrom`, `dateTo`) | Admin | PDF izvještaji |
| GET | `/api/statistics/recommendations/summary?dateFrom&dateTo` | Admin | Prikazi, klikovi, CTR, udio narudžbi s preporučenim jelom |
| GET | `/api/statistics/recommendations/ctr-over-time?dateFrom&dateTo&period` | Admin | CTR po danima ili mjesecima (`period` = `Day` ili `Month`) |
| GET | `/api/statistics/recommendations/items?dateFrom&dateTo&search&sortBy&sortDesc&onlyWithoutClicks&page&pageSize` | Admin | Prikazi, klikovi i CTR po jelu (`sortBy`: `shown`, `clicked`, `ctr`, `name`) |
| POST | `/api/admin/recommender/recalculate` | Admin | Ručno pokretanje preračuna |
| GET | `/api/admin/recommender/status` | Admin | Vrijeme zadnjeg preračuna, broj jela i parova |
| GET | `/api/admin/recommender/profile/{userId}` | Admin | Signali i najjače osobine profila gosta |
