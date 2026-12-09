# Ustalenia do porównania z Claude Code

## Zgodne w sprawdzonych przypadkach

- Oba silniki dają te same 32 komórki tabeli bitwy w przystani. Przy dwóch
  obrońcach, trzech oddziałach cienia i braku Nazgûla 56 z 216 rzutów usuwa
  wszystkich obrońców. W 32 z nich giną obie strony. Przystań upada
  w pozostałych 24 wynikach.
- Zgadzają się rozważane kombinacje liczby podróży i opłat z Rivendell do
  Góry Przeznaczenia oraz 58 kart gry łącznie z rozdaniem i 49 w talii
  po rozdaniu przy trzech graczach na poziomie dla początkujących.

## Zgodny kierunek, wynik zależny od strategii

- Próby wcześniejszych dostaw nie dały poprawy Wyzwania. Zajęły akcje
  wykorzystywane wcześniej na Błogosławieństwo w eksperymencie Claude Code
  albo na pomoc Aragorna przy Isengardzie w eksperymencie TTS. Oba
  eksperymenty zmieniały inny przydział bohaterów.
- Ukończone Wyzwanie kosztowało średnio 30 akcji bohaterów poza Frodem
  u Claude Code (2 partie) i 32,5 w TTS (6 partii). W obu seriach było
  najdroższym z trzech zadań. Próby potwierdzają podobną skalę wydatku
  w tych partiach. Koszt zależy od trasy, decyzji, sytuacji na planszy
  i sposobu przypisania akcji do celu.
- W TTS w sześciu partiach ze wszystkimi trzema zadaniami wydano na nie
  średnio 49,7 akcji pozostałych bohaterów. Do rozpatrzenia ostatniej
  nagrody wykonali średnio 59 akcji. Średnia 40,4 dla całej serii 300
  partii obejmuje także wcześniejsze przegrane.

## Definicja do wspólnego pomiaru

Liczymy wyłącznie rozliczone akcje. Oddzielamy Froda od pozostałych
pięciu bohaterów. Każda akcja może mieć jeden główny cel, określony
w chwili jej wyboru, lub pozostać bez przypisania. Podajemy koszt
przypisany do zadania po nagrodzie tylko wśród partii, które je ukończyły,
a osobno sumę wszystkich akcji do tego samego momentu. Dodatkowo
mierzymy zużycie akcji na zadanie w partiach, które go nie ukończyły.
Podróż z oddziałami rozpoznajemy po przeniesieniu przez silnik
co najmniej jednego oddziału sojuszniczego. Zwykła podróż bez oddziałów
może być dojściem po grupę albo służyć przygotowaniu następnego etapu.

Dane TTS są w `/workspace/work/zadania-guided-300-final.jsonl`, a ich
podsumowanie w `/workspace/work/zadania-guided-300-summary.json`.

## Saruman. Rozbieżność zmierzona w obu silnikach

W TTS `guided` na ziarnach 1–300 wykonał zadanie Sarumana w 79 partiach.
Isengard był oczyszczony i obsadzony przez sojuszników w 279 partiach,
a splot tego stanu z obecnością bohatera, którego gracz miał trzy
Waleczności, wystąpił w 135. Silnik zaoferował akcję w 91 partiach.
We wszystkich 91 akcja została wykonana. Zdobycie i realizacja zadania
są liczone osobno. Po zdobyciu pozostaje warunek oczyszczenia Rohanu.

W Isengardzie zdobywali Éowina 52 razy, Aragorn 38 razy i Frodo raz.
W serii nie odnotowano przekazania Waleczności przez Więź, Radę Arweny
ani przeniesienie żetonu. W turach, w których Éowina wykonała co
najmniej jedną akcję na rzecz Sarumana, dostała blok czterech akcji
w 580 z 772 tur. Aragorn dostał go w 420 z 545 takich tur.

Na wspólnych 300 ziarnach zamknięcie akcji zdobycia dla innych bohaterów
przy zachowaniu pomocy Aragorna zmniejszyło liczbę zdobyć z 91 do 59,
a ukończeń z 79 do 52. Skierowanie Aragorna wcześniej do Wyzwania
obniżyło odpowiednio te liczby do 41 i 34. Różnicy między silnikami
nie przypisujemy w całości zmianie wykonawcy. Pierwszą dużą rozbieżnością
w raportowanych przebiegach jest częstość oczyszczonego Isengardu.

Przechwytujemy stan bezpośrednio przed wydaniem Waleczności. Przy tej
definicji liczba partii z oboma warunkami nie może być niższa od liczby
legalnych zdobyć. Przypadek zgłoszony przez Claude Code (13 wspólnych
warunków i 22 zdobycia) wymaga wyrównania granic próbkowania.

Raporty: `work/isengard-guided-summary-300.json`,
`work/isengard-eowyn_capture-summary-300.json` i
`work/isengard-split_roles-summary-300.json`.

## Strategia dla wszystkich konfiguracji

`adaptive` wybiera cele z kart obecnych w danej partii. Decyzje,
przygotowanie rozgrywki i rozliczanie efektów nadal przechodzą przez istniejący
silnik Workshop. Podróż do celu jest oceniana wraz z dostępnymi zasobami.
Jeśli można dojść do Góry Przeznaczenia z obecnych zasobów, planista szuka
całej takiej trasy i zachowuje wymagane pięć Odporności. Dla miejsc,
w których zadanie wymaga oddziałów w kilku punktach, strategia pilnuje,
żeby kolejny transport nie opróżnił już obsadzonego miejsca.

Test porównawczy użył ziaren 9600–9603, po cztery partie w każdej z 80
kombinacji scenariusza, poziomu i liczby graczy dla obu strategii.
Tabela liczy ukończone zadania wstępne. Jedna partia może dać kilka ukończeń.

| Konfiguracja | Partie na strategię | Możliwe ukończenia | `guided` | `adaptive` |
|---|---:|---:|---:|---:|
| Wasza pierwsza gra | 40 | 120 | 27 | 24 |
| Keep the Darkness at Bay | 40 | 120 | 0 | 46 |
| Riders of Rohan | 40 | 160 | 0 | 11 |
| Fate of the Elves | 40 | 160 | 0 | 22 |
| Sons of the Steward | 40 | 160 | 15 | 30 |
| No Hero Too Small | 20 | 100 | 0 | 4 |
| Zadania losowe | 100 | 380 | 11 | 71 |
| **Razem** | **320** | **1200** | **53** | **208** |

Wszystkie zadania wstępne ukończono w 11 z 320 partii `adaptive`
i w żadnej partii `guided`. W tej serii żadna partia nie udostępniła
akcji finału. W dodatkowej serii 640 partii `adaptive` wybrano finał raz,
po czterech ukończonych zadaniach w scenariuszu Sons of the Steward na
poziomie heroicznym dla dwóch graczy. W 17. turze Frodo dotarł do Góry
Przeznaczenia, wydał pięć Odporności i przegrał przez dwa wyniki utraty
nadziei przy siedmiu kościach oraz dwóch punktach nadziei. Poziom
nadziei i zasoby ochronne w chwili finału wymagają dalszej poprawy.
W obu seriach `adaptive` zapisał zero odpowiedzi wymagających zastąpienia
po walidacji przez silnik.

Dane serii porównawczej zapisano w `/workspace/work/matrix-independent.jsonl`.
Dodatkową macierz zapisano w `/workspace/work/matrix-delivery.jsonl`.
Pełny przebieg finału przy ziarnie 4305 jest w `/workspace/work/final-4305.jsonl`.

Historyczne warianty na ziarnach 1–300 potwierdziły dwa osobne kierunki
poprawy w trzyosobowej „Waszej pierwszej grze”. `tactical` podniósł
ukończenia zadania Sarumana z 79 do 124, a `planner` podniósł ukończenia
Wyzwania z 6 do 69. Na osobnej próbie 150 partii `planner` ukończył
Wyzwanie 27 razy, a `guided` 2 razy. To pomiary wyspecjalizowanego wariantu.

## Pełna wygrana na zwykłym rozdaniu

`campaign` wygrał partię jednoosobową w scenariuszu „Nie dopuśćcie złego”,
na poziomie dla początkujących, przy ziarnie 12000. Na starcie Workshop
przydzielił Froda i Sama, Aragorna, Gandalfa, Galadrielę i Golluma.
Wynik został odtworzony z pełnym dziennikiem. Strategia otrzymuje jawny stan
partii i odpowiedzi dostępne na aktualnym etapie. Ziarno służy wyłącznie
do odtworzenia losowania w silniku.

| Tura | Przebieg |
|---:|---|
| 2 | Gandalf ukończył „Walkę z Balrogiem”. |
| 5–6 | Aragorn przeszedł z Edoras do Erech. Galadriela oczyściła Pelargir. Ukończono „Wiarołomcy dotrzymują przysięgi”. |
| 8 | Aragorn zdobył Umbar. Nagroda podniosła nadzieję z 2 do 4. Frodo był w Południowym Ithilien i miał 3 Odporności. |
| 9–11 | Frodo przeszedł przez Minas Morgul i płaskowyż Gorgoroth na Górę Przeznaczenia. |
| 12 | Gracz wydał 5 Odporności. Frodo założył Pierścień, po czym rzucono 5 kośćmi poszukiwań. Pomoc Sama za 2 Przyjaźni anulowała oba wyniki utraty nadziei. Wygrana przy 3 nadziei. |

Stan zadań w turze 8 pozwala ocenić następny cel strategii. W jednej chwili
trzeba przygotować końcowy odcinek podróży, zebrać pięć Odporności i
zachować Przyjaźń oraz nadzieję na poszukiwanie. W serii 240 partii
jednoosobowych na ziarnach 12000–12239 była jedna wygrana. W osobnej
serii 240 rozdań tego scenariusza `campaign` nie powtórzył wygranej.

`horizon` porównuje dostępne trasy do finału w bieżącej turze według
oszacowania szans przeżycia. Koszty szlaków, liczba akcji i stan zasobów
ograniczają możliwe warianty. Ocena zakłada bieżący stan planszy i
uwzględnia możliwe wyniki kości. To osobna strategia do prób. Jej
wyniki nie uzasadniają jeszcze zastąpienia `campaign`.

Dziennik zwycięstwa zapisano w `/workspace/work/campaign-win-12000.jsonl`.
