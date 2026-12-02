# Sofra — informacioni sistem za upravljanje poslovanjem restorana

Seminarski rad · Razvoj softvera II · Fakultet informacijskih tehnologija Mostar · 2025/2026
Sadžid Marić, IB230074 · naziv baze: `230074`

## Šta aplikacija radi

Sofra pokriva svakodnevni rad jednog restorana i za osoblje i za goste:

- **Gost** (mobilna aplikacija) pregleda meni i obavijesti (i bez prijave), naručuje za stolom (QR kod) ili za ponijeti, plaća
  karticom (Stripe) ili gotovinom, prati narudžbu uživo, rezerviše stol, ocjenjuje jela, vodi listu omiljenih i dobija
  **objašnjive preporuke jela** („Jer često naručujete roštilj“).
- **Konobar, kuhar i menadžer** (desktop aplikacija) vode narudžbe i kuhinju, stolove i rezervacije, meni s normativima, zalihe,
  osoblje i smjene, recenzije, promocije i obavijesti, te dobijaju PDF izvještaje (promet, zalihe, rezervacije) i statistiku
  prodaje, uključujući uspješnost preporuka.

## Komponente

| Folder | Šta je | Tehnologija |
|---|---|---|
| `Sofra.API` | Glavni REST API, SignalR hub-ovi (notifikacije i narudžbe uživo), Stripe, PDF izvještaji, objavljivanje događaja na RabbitMQ | ASP.NET Core, .NET 10, EF Core, SQL Server |
| `Sofra.Worker` | Pomoćni servis u **zasebnom kontejneru**: sluša RabbitMQ i radi stvarne zadatke (e-mail, upis notifikacija, noćni preračun modela preporuka) | .NET Worker Service |
| `Sofra.Shared` | Dijeljeni modeli događaja i konstante uloga | .NET biblioteka |
| `sofra_desktop` | Aplikacija za osoblje i menadžment | Flutter (Windows) |
| `sofra_mobile` | Aplikacija za goste | Flutter (Android) |
| `docker-compose.yml` | SQL Server, RabbitMQ, API i Worker | Docker Compose |

Detaljan opis sistema preporuke (signali, formule, keširanje, mjere uspješnosti): [`docs/recommender-dokumentacija.md`](docs/recommender-dokumentacija.md).

## Prerekviziti

| Šta | Za šta | Verzija |
|---|---|---|
| Docker Desktop (Compose v2) | API, Worker, baza, RabbitMQ | noviji od 24 |
| .NET SDK | samo za lokalni rad i testove van Dockera | 10.0 |
| Flutter | desktop i mobilna | stable 3.47 (Dart 3.13) |
| Visual Studio s radnim opterećenjem **Desktop development with C++** | build Windows aplikacije | 2022 ili noviji |
| Android Studio: **Android SDK Platform 35** i **NDK 28.2.13676358** (SDK Manager → SDK Tools → NDK (Side by side)) | build mobilne i Android emulator | — |

Za pokretanje samog API-ja (bez klijenata) dovoljan je Docker.

## Pokretanje od nule

1. **Konfiguracija.** Kopirajte primjer i po potrebi popunite vrijednosti (sve postavke su samo u `.env`, ništa nije u kodu):

   ```
   cp .env.example .env
   ```

   Zadane vrijednosti dovoljne su da sve podigne i radi (prijava, meni, narudžbe, rezervacije, preporuke). Za dodatne funkcije
   upišite:
   - `Stripe__SecretKey`, `Stripe__PublishableKey`, `Stripe__WebhookSecret` — test ključevi sa dashboard.stripe.com (kartično plaćanje);
   - `Smtp__*` — SMTP račun (npr. Mailtrap) za e-mailove; bez njega Worker bilježi grešku slanja i nastavlja rad.

   `.env` se nikad ne commit-a.

2. **Servisi:**

   ```
   docker compose up --build
   ```

   Podiže SQL Server (baza `230074`), RabbitMQ, API i Worker. Migracije i seed podataka (korisnici, meni sa slikama, ~300 narudžbi,
   rezervacije, recenzije, interakcije) izvršavaju se automatski pri prvom startu API-ja.

   | Šta | Adresa |
   |---|---|
   | API | http://localhost:5000 |
   | Swagger | http://localhost:5000/swagger |
   | Provjera rada | http://localhost:5000/health |
   | RabbitMQ upravljanje | http://localhost:15672 (korisnik `sofra`, lozinka `sofra`) |

   > **Preporuke su prazne prvih ~30 sekundi.** Pri prvom pokretanju Worker tek treba izračunati model preporuka (statistika jela i
   > parovi); to API zatraži 30 s nakon starta. Do tada sekcije „Preporučeno za vas“ i „Popularno ove sedmice“ ostaju prazne —
   > to nije greška. Poslije toga se model preračunava svake noći u 03:00 (UTC), a administrator ga može pokrenuti i ručno
   > (desktop → Statistika → Model preporuka).

3. **Desktop** (Windows):

   ```
   cd sofra_desktop
   flutter pub get
   flutter run -d windows --dart-define=API_BASE_URL=http://localhost:5000
   ```

4. **Mobilna** (Android emulator; API je s emulatora dostupan kao `10.0.2.2`):

   ```
   cd sofra_mobile
   flutter pub get
   flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:5000 --dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_...
   ```

   `STRIPE_PUBLISHABLE_KEY` je potreban samo za plaćanje karticom; bez njega aplikacija kartičnu opciju prikazuje onemogućenu uz
   objašnjenje, a gotovina radi. ID emulatora saznate sa `flutter devices`.

## Test korisnici

Lozinka svih naloga je **`test`**.

| Ko | Korisničko ime | Gdje se prijavljuje |
|---|---|---|
| Menadžer (Admin) | `desktop` ili `admin` | desktop |
| Konobar | `konobar` | desktop |
| Kuhar | `kuhar` | desktop |
| Gost | `mobile` | mobilna |

Mobilna prihvata samo goste, a desktop samo osoblje.

## Plaćanje karticom (Stripe sandbox)

Plaćanje je stvarno Stripe test okruženje, ne simulacija: server kreira PaymentIntent, a uspjeh potvrđuje **isključivo webhook**.
Zato uz aplikaciju mora raditi Stripe CLI:

```
stripe listen --forward-to localhost:5000/api/payments/webhook
```

Ispisani `whsec_...` upišite u `Stripe__WebhookSecret` u `.env` i ponovo pokrenite API (`docker compose up -d --force-recreate api`).

Test kartica: **`4242 4242 4242 4242`**, bilo koji budući datum isteka i bilo koji CVC (kartica koju banka odbija: `4000 0000 0000 0002`).

## Build za predaju

```
powershell -File scripts/build-release.ps1
```

Gradi `app-release.apk` (API adresa `10.0.2.2:5000`) i Windows aplikaciju (`localhost:5000`) i pakuje ih u `fit-build-gggg-mm-dd.zip`
bez `.env`. Ručno: `flutter build apk --release --dart-define=API_BASE_URL=http://10.0.2.2:5000` u `sofra_mobile` i
`flutter build windows --release --dart-define=API_BASE_URL=http://localhost:5000` u `sofra_desktop`.

## Testovi

```
dotnet test Sofra.API.Tests          # logika sistema preporuke
cd sofra_desktop && flutter test
cd sofra_mobile && flutter test
```

## Napomene

- Sva vremena su u bazi i API-ju UTC; radno vrijeme i rezervacije se računaju u zoni `Restaurant__TimeZone` (zadano `Europe/Sarajevo`).
- Docker image tagovi su fiksirani (`mssql/server:2022-CU27-ubuntu-22.04`, `rabbitmq:3.13-management`, `dotnet/*:10.0`).
- Zaustavljanje: `docker compose down`; sa `-v` se briše i baza, pa se seed ponovo primjenjuje pri sljedećem startu.
