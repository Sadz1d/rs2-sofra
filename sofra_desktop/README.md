# sofra_desktop

Administrativna aplikacija restorana Sofra (Flutter, Windows) za menadžera, konobare i kuhare. Gosti koriste `sofra_mobile`;
prijava gosta u ovu aplikaciju se odbija porukom.

## Pokretanje

```
flutter run -d windows --dart-define=API_BASE_URL=http://localhost:5000
```

`API_BASE_URL` se čita jednom (`String.fromEnvironment`). Preduslov je pokrenut API (`docker compose up --build` u korijenu
repozitorija) i Flutter s uključenom Windows podrškom (Visual Studio s radnim opterećenjem „Desktop development with C++“).

## Prijava

| Uloga | Korisničko ime | Lozinka | Šta vidi |
|---|---|---|---|
| Menadžer | `desktop` ili `admin` | `test` | sve module |
| Konobar | `konobar` | `test` | samo module svoje uloge (npr. narudžbe, stolovi, rezervacije) |
| Kuhar | `kuhar` | `test` | samo module svoje uloge (npr. kuhinjski prikaz, zalihe) |

## Moduli

Dashboard, Narudžbe, Kuhinja, Stolovi, Rezervacije, Meni (s normativima), Zalihe (s historijom kretanja), Osoblje i smjene,
Recenzije, Promocije, Obavijesti, Izvještaji (PDF: promet, zalihe, rezervacije), Statistika (uključujući uspješnost preporuka
i upravljanje modelom preporuka) i Šifarnici.

## Testovi

```
flutter test
flutter analyze
```
