# Audyt mechanik pierwszego scenariusza

Podstawą porównania jest [polska instrukcja wydawcy](https://files.rebel.pl/files/instrukcje/Instrukcja_Wladca-Pierscieni-Los-Druzyny-Pierscienia.pdf)
i przypięta wersja [moda z Warsztatu Steam](https://steamcommunity.com/sharedfiles/filedetails/?id=3840490293).
Próby uruchamiają kod moda. Scenariusze testowe ustawiają wybrane stany
planszy, a w próbie przegranej finału ustawiają wynik rzutu.

## Materiały wideo

| Film | Dostępne informacje |
|---|---|
| [Sam Przy Planszy #15](https://youtu.be/3klxggf0XF4) | Tytuł i szczegółowy spis rozdziałów. Rozdziały 12:22, 15:25, 17:15 i 19:24 są punktami odniesienia do podróży Froda, ataku, utraty przystani i kart cienia. |
| [Zaku BoardGames](https://youtu.be/ECc-Z16tgew) | Tytuł i potwierdzony format poradnika. |
| [Planszowe Bestie #766](https://youtu.be/Ur8pgzw_TTc) | Tytuł i potwierdzony format poradnika. |
| [Planszowe Bestie #767](https://youtu.be/VqjQu4BzaCw) | Tytuł, opis i czas 1:49:22. Kopia opisu w [indeksie GridVids](https://gridvids.com/planszowe-bestie/wladca-pierscieni-los-druzyny-pierscienia-rozgrywka-planszowe-bestie-767-13-10-2026). |

Ponowna próba z 7 grudnia 2026 objęła cztery strony filmu, zapytania
o metadane YouTube i udostępnioną przeglądarkę. Bezpośrednie próby
HTTP zwróciły odmowę 403 przy zestawianiu połączenia. Przeglądarka
zgłosiła błąd tunelu połączenia. Wcześniej zapisane odpowiedzi
odtwarzacza nie zawierają ścieżek napisów. Publiczny indeks #767
jest dostępny i zawiera opis, w którym autorzy zapowiadają podróż
do Góry Przeznaczenia i zadania poboczne.

Czasy rozdziałów z wideoinstrukcji Sam Przy Planszy można połączyć
z punktami audytu. Podróż Froda (12:22) odpowiada instrukcji na s. 11,
atak (15:25) s. 13, utrata przystani (17:15) s. 16, a karty Cienia
(19:24) s. 15–17. To indeks tematów zapisany na podstawie rozdziałów.
Ocena tego, jak grano w #767, wymaga treści nagrania oraz komentarzy.

## Wynik testów

- S. 4–8. Startowe talie, dziewięć Nazgûli, dwie karty specjalne w
  odrzuconych i jedno Mroczne Niebo w każdym stosie.
- S. 10–12. Obie kolejności bloków akcji, płatność Ostrożności przez
  gracza zabierającego Froda, kości poszukiwania i ochrona przystani
  przed Ujawnieniem.
- S. 13–20. Poprzedni wyczerpujący test upadku przystani, wybór sekcji
  z rewersu następnej karty, tasowanie odrzuconych na wierzch, brak
  posiłków w zdobytym Isengardzie, braki kart i oddziałów oraz
  równorzędne kroki Nazgûla.
- S. 12 i 19. Finał wydaje pięć Odporności. Przeprowadzono wygraną
  bez kości i przegraną przy siedmiu kościach i jednym punkcie nadziei.

## Rozbieżności

**Machinacje Sarumana, s. 19.** Instrukcja daje aktywnemu graczowi
decyzję, kiedy gracze się nie zgadzają. Mod przyznaje rozstrzygnięcie
większości i woła aktywnego tylko przy remisie. Test rejestruje wiersz
`documented_difference` dla głosów Czerwony → Rozpacz, Biały i Niebieski
→ Złamanie przysięgi. Tu większość moda daje Złamanie przysięgi. Historyczna
polityka wybierała tę samą opcję dla wszystkich graczy, więc ten przykład
nie wyjaśnia wyników wcześniejszych serii.

**Domyślne odpowiedzi strategii.** Gdy strategia nie wybiera odpowiedzi,
host używa uzgodnionego zachowania bazowego albo domyślnej odpowiedzi moda.
Na przykład w dziesięciu partiach `guided` wszystkie 20 oddanych głosów
Machinacji szło na pierwszą opcję. W 18 z 26 pytań o Waleczność strategia
oddała decyzję ustawieniu domyślnemu moda, które wybierało wydatek.
Te wybory są legalne. Należy je odróżniać od celowych decyzji obronnych.

Dziennik `--trace` od wersji 3 odróżnia w polu `answer_source` decyzje
strategii (`strategy`), odpowiedzi bazowe (`baseline`), domyślne moda
(`workshop_default`) i odpowiedzi po odrzuceniu odpowiedzi przez kontrolę
(`validation_fallback`).

Do pełnego pokrycia pozostają m.in. wyjątkowe zdolności, wszystkie
karty zdarzeń i zadania poza pierwszym scenariuszem, rozszerzenia
oraz wariant jednoosobowy.
