# sofra_mobile

Klijentska aplikacija za goste restorana Sofra (Flutter, Android). Osoblje koristi `sofra_desktop`; prijava korisnika
koji nije Gost se odbija porukom.

## Pokretanje

```
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:5000
```

`API_BASE_URL` se čita jednom (`String.fromEnvironment`); na emulatoru je API na `10.0.2.2`. Test korisnik: `mobile` / `test`.
Prvi build traži Android SDK Platform 35 i NDK (SDK Manager → SDK Tools → NDK (Side by side)).

## Struktura (`lib/`)

| Folder | Sadržaj |
|---|---|
| `services/` | `ApiClient` (jedini sloj koji zna za HTTP: Bearer token, `PagedResult`, tipizovane greške, jedno osvježavanje tokena na 401), `AuthService`, `SignalRService` (oba huba, reconnect), `TokenStore` (flutter_secure_storage); `MenuService`, `ReviewService`, `PromotionService`, `NewsService`, `OrderService`, `FavoriteService` (jedan servis po području API-ja) |
| `providers/` | `AuthProvider` (prijava, registracija, reset i promjena lozinke, automatska prijava), `NotificationProvider` (brojač nepročitanih uživo), `HomeProvider` (sekcije početnog ekrana, svaka se učitava zasebno), `FavoritesProvider` (zajedničko stanje srca, optimistična promjena s povratom) |
| `models/` | Modeli i `ApiException` s greškama po poljima |
| `screens/` | `auth/` (prijava, registracija, zaboravljena/reset/promjena lozinke), `shell/` (`AuthGate`, donja navigacija), `home/` (početna), `menu/` (meni, filteri, detalji jela s recenzijama), `favorites/` (omiljena jela), `profile/` (privremeno: omiljena, promjena lozinke i odjava), `notifications/` (privremeno) |
| `widgets/` | Zajedničke komponente: `AppDialog` (sa „X“), `AppDropdown`, `AppTextField` (greške ispod polja), `PagedListView`, `SearchField`, stanja učitavanja/praznog/greške, toast, potvrda, `AppNetworkImage` (cached_network_image s placeholderom), `MenuItemCard`, `FavoriteButton`, `RatingBadge`, `TagPill` |
| `utils/` | `routes.dart` (imenovane rute i tabovi), `FormSubmitMixin`, `PagedListController`, `Validators` |
| `theme/` | Jedan `ThemeData`, paleta i razmaci; fontovi (Poppins, Inter) su lokalni asseti |

Greške servera (422) idu ispod odgovarajućeg polja; ostale poruke se prikazuju u formi, nikad u dijalogu.

## Testovi

```
flutter analyze
flutter test
```
