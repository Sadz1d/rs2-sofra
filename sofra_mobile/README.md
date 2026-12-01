# sofra_mobile

Klijentska aplikacija za goste restorana Sofra (Flutter, Android). Osoblje koristi `sofra_desktop`; prijava korisnika
koji nije Gost se odbija porukom.

## Pokretanje

```
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:5000
```

`API_BASE_URL` se čita jednom (`String.fromEnvironment`); na emulatoru je API na `10.0.2.2`. Test korisnik: `mobile` / `test`.
Prvi build traži Android SDK Platform 35 i NDK (SDK Manager → SDK Tools → NDK (Side by side)).

### Plaćanje karticom (Stripe sandbox)

Kartica radi samo uz javni ključ (`pk_test_...`) koji se prosljeđuje pri pokretanju; bez njega aplikacija ne nudi
karticu (uz razlog na ekranu), a gotovina radi normalno:

```
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:5000 --dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_xxx
```

Potvrdu plaćanja daje isključivo webhook, pa uz aplikaciju mora raditi i `stripe listen --forward-to localhost:5000/api/payments/webhook`
(njegov `whsec_...` ide u `Stripe__WebhookSecret` u `.env`, nakon čega treba ponovo pokrenuti API). Test kartice: `4242 4242 4242 4242`
(uspjeh), `4000 0000 0000 0002` (odbijena), uz bilo koji budući datum i CVC.

Korpa se čuva lokalno (`shared_preferences`, zasebno za svakog gosta) i preživljava restart. Skener QR koda traži dozvolu kamere;
ako je odbijena ili uređaj nema kameru, kod stola se unosi ručno (npr. `QR-TERASA-10`).

## Struktura (`lib/`)

| Folder | Sadržaj |
|---|---|
| `services/` | `ApiClient` (jedini sloj koji zna za HTTP: Bearer token, `PagedResult`, tipizovane greške, jedno osvježavanje tokena na 401), `AuthService`, `SignalRService` (oba huba, reconnect), `TokenStore` (flutter_secure_storage); `MenuService`, `ReviewService`, `PromotionService`, `NewsService`, `OrderService` (lista, historija, quote, kreiranje, otkazivanje, račun u PDF-u), `ReservationService` (zone, slobodni termini, rezervacije), `NotificationService`, `ProfileService`, `PhotoPicker` (izbor slike iz galerije iza interfejsa), `FavoriteService`, `TableService` (sto po QR kodu), `PaymentService` (Stripe intent), `CardPaymentGateway` (Stripe PaymentSheet iza interfejsa), `CartStorage` (lokalno čuvanje korpe) - jedan servis po području API-ja |
| `providers/` | `AuthProvider` (prijava, registracija, reset i promjena lozinke, automatska prijava), `NotificationProvider` (brojač nepročitanih uživo), `OrderDetailProvider` (narudžba s ocjenama), `ReservationBookingProvider` (datum, gosti, zona, slobodni termini), `ProfileProvider` (profil i slika), `HomeProvider` (sekcije početnog ekrana, svaka se učitava zasebno), `FavoritesProvider` (zajedničko stanje srca, optimistična promjena s povratom), `CartProvider` (korpa: stavke, tip, sto, promo kod, provjera jela pri otvaranju, iznosi isključivo sa servera), `CheckoutProvider` (kreiranje narudžbe i plaćanje; čeka potvrdu servera), `OrderTrackingProvider` (praćenje narudžbe uživo) |
| `models/` | Modeli i `ApiException` s greškama po poljima |
| `screens/` | `auth/` (prijava, registracija, zaboravljena/reset/promjena lozinke), `shell/` (`AuthGate`, donja navigacija), `home/` (početna), `menu/` (meni, filteri, detalji jela s recenzijama), `favorites/` (omiljena jela), `cart/` (korpa, odabir stola QR-om ili kodom), `checkout/` (plaćanje), `orders/` (historija, detalji, praćenje, ocjenjivanje, račun u PDF-u), `reservations/` (nova rezervacija, moje rezervacije, detalj), `notifications/` (lista uživo), `news/` (obavijesti restorana), `profile/` (podaci, slika, izmjena) |
| `widgets/` | Zajedničke komponente: `AppDialog` (sa „X“), `AppDropdown`, `AppTextField` (greške ispod polja), `PagedListView`, `SearchField`, stanja učitavanja/praznog/greške, toast, potvrda, `AppNetworkImage` (cached_network_image s placeholderom), `MenuItemCard`, `FavoriteButton`, `AddToCartSheet`, `CartButton`, `QuantityStepper`, `OrderTotals`, `QrScannerView`, `SubmitButton`, `RatingBadge`, `TagPill` |
| `utils/` | `routes.dart` (imenovane rute i tabovi), `FormSubmitMixin`, `PagedListController`, `Validators` |
| `theme/` | Jedan `ThemeData`, paleta i razmaci; fontovi (Poppins, Inter) su lokalni asseti |

Greške servera (422) idu ispod odgovarajućeg polja; ostale poruke se prikazuju u formi, nikad u dijalogu.

## Testovi

```
flutter analyze
flutter test
```
