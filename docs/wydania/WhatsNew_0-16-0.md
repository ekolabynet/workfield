# WorkFieldGIS 0.16.0 „Generic Ginkgo” (Rather Stable)

Wydanie z 15.12.2026. Nowa seria „Generic Ginkgo”. Zastępuje 0.14.51.

## Identyfikatory drzew bez powtórzeń

- Nowe drzewo zawsze dostaje własny identyfikator. W wersjach 0.14.48–0.14.53 projekt, który miał zapamiętaną wartość pola uuid, przenosił identyfikator poprzedniego drzewa na nowe. Zdjęcia takich drzew mieszały się między nimi.
- Pole uuid i numer obiektu nie mają już pinezki „zapamiętaj”.
- Sprawdzone na telefonie w projekcie z zapamiętanym uuid: nowe drzewa mają różne identyfikatory, a zdjęcia są przypięte poprawnie.
- Drzewa zebrane wcześniej, z poprawnym identyfikatorem, nie wymagają żadnej zmiany.

## Projekty w pamięci wewnętrznej telefonu, nie na karcie SD

- Pomiar na tym samym projekcie: karta SD → pamięć wewnętrzna telefonu.
  - otwarcie projektu: około 10 s → około 4 s;
  - zapis zdjęcia do obiektu: 0,4–0,8 s → 0,15–0,2 s;
  - zapis zmian w formularzu: 0,25 s → 0,1 s.
- Zalecenie: projekty do pracy w terenie trzymać w pamięci wewnętrznej, a kartę na kopie zapasowe.

## Pomiar pracy aplikacji

- Aplikacja zapisuje w dzienniku telefonu czas etapów: otwarcie każdej warstwy, prace po otwarciu projektu, zapis obiektu, zapis formularza, uruchomienie aparatu i przyjęcie zdjęcia. Skrypt skrypty/perf_watch.sh pokazuje je na osi czasu razem z przestojami ekranu.
- Mniejsze zużycie: przegląd danych projektu liczony raz przy otwarciu, ograniczona pamięć podręczna rastrów, rzadsze próbkowanie czujnika położenia telefonu.

## Bez zmian od 0.14.51

- Poprawka przestojów przy zdjęciach, lżejsze miniatury i podgląd aparatu, wyłączony dziennik nieba.
- Funkcje wycofane czasowo w 0.14.51 (pinezki przy każdym polu, aparat w nagłówku formularza, zwarta tabela atrybutów i inne) wrócą pojedynczo, po pomiarze.

## Znane ograniczenia

- Zapis nowego obiektu trwa około 0,4 s także w pamięci wewnętrznej.
- Otwarcie projektu z karty SD nadal trwa około 10 s.

---
APK: arm64-v8a · versionCode 1600 · md5 `0c555dab351e6c9b1ce5658295073349`
