# Co doprowadziło do wygranej w „Nie dopuśćcie złego”

`campaign` wygrał partię jednoosobową przy ziarnie 12000 oraz partię
dwuosobową przy ziarnie 24153. Wspólny przebieg obejmował wczesną walkę
z Balrogiem, przeniesienie walki z Umbaru do Pelargiru po ruchu Aragorna
z Edoras do Erech oraz przejście Froda przez Szare Przystanie do Dol Amroth.
W obu partiach Odporność pozostawała brakującym zasobem także po ukończeniu
pozostałych zadań.

## Co widział bot

Przy wyborze akcji bot otrzymywał jawną planszę, pozycje bohaterów, oddziały,
Nazgûle, położenie Oka, nadzieję, stan zadań, ręce i żetony. Silnik oferował
legalne akcje oraz dostępne cele podróży. Do planowania bot używał tych
informacji i punktacji własnej strategii. Przykładowo 91 punktów za atak
to priorytet akcji, a nie 91% szans powodzenia.

Bot reagował na wynik rzutu, kiedy silnik go pokazał. Karty z wierzchu talii
gry mógł ocenić w chwili ujawnienia ich przez Przewidywanie Elronda.
Szczegóły dalszej kolejności talii i przyszłe wyniki kości pozostawały
po stronie silnika. Część potwierdzeń oraz odpowiedzi uzupełniających
pochodziła z domyślnych ustawień Workshop. W szczególności liczba kości
ataku Galadrieli w Pelargirze wynikała z domyślnego wyboru maksymalnej
dostępnej liczby kości.

## Partia jednoosobowa 12000

Skład to Frodo i Sam, Aragorn, Gandalf, Galadriela i Gollum. Nadzieję
podano na koniec danej tury, a w ostatnim wierszu po finale.

| Tura | Nadzieja | Decyzje i rozstrzygnięcia |
|---:|---:|---|
| 1 | 4 | Aragorn ruszył w kierunku Edoras. Frodo wykorzystał Przygotowania z kartą Eriadoru, dzięki czemu Wsparcie Elronda dało dodatkową Przyjaźń. Pierwsze Mroczne niebo zastało Froda w krainie, na którą patrzyło Oko, i kosztowało 2 nadziei. |
| 2 | 4 | Gandalf wykonał „Walkę z Balrogiem”. Wypadły dwa wyniki bez straty nadziei i jeden kosztujący 2. Bot opłacił zapobieżenie stracie dwiema Walecznościami. Frodo zapłacił Ostrożność za uniknięcie poszukiwania podczas przejścia do Szarych Przystani. Osobne poszukiwanie od karty Cienia i tak nastąpiło. Przy siedmiu kościach Pomoc Sama oraz przystań pozwoliły uniknąć utraty nadziei. Przewidywanie Elronda dostarczyło drugą Odporność. |
| 3 | 1 | Galadriela przemieściła oddziały w kierunku Pelargiru. Frodo opuścił przystań i poszedł do Ered Luin, aby pomóc w zadaniu Umbaru. Przed tym ruchem Drużyna miała 4 nadziei, 0 Ostrożności i 0 Przyjaźni, a w Eriadorze było 7 Nazgûli. Poszukiwanie zabrało 3 nadziei. |
| 4 | 1 | Gollum odzyskał kartę Ostrożności ze stosu odrzuconych. Frodo wrócił do Szarych Przystani z opłaconym uniknięciem poszukiwania. Lembasy dały Gollumowi dwie dodatkowe akcje. Rozstrzygnięto Machinacje Sarumana przez usunięcie oddziałów. |
| 5 | 1 | Aragorn zapłacił Ostrożność za szlak z Edoras do Erech. Przysięga przeniosła oddziały Cienia z Umbaru do Pelargiru i dodała tam kolejne dwa. Frodo wydał 2 Przyjaźni na przejście do Dol Amroth. To pozwoliło opuścić Eriador bez rzutu poszukiwania po dotarciu. |
| 6 | 2 | Galadriela doszła do Pelargiru i wykonała dwa ataki po trzy kości. Pierwszy usunął 3 oddziały Cienia, drugi 2. Ukończenie „Wiarołomcy dotrzymują przysięgi” przywróciło 1 nadziei. Frodo wszedł do oczyszczonego Pelargiru. Dary od elfów dały trzecią Odporność. |
| 7 | 2 | Frodo przeszedł do Południowego Ithilien bez kości poszukiwania. Gollum przeszedł przez Pelargir do Umbaru. |
| 8 | 4 | Aragorn wszedł do Umbaru z oddziałami sojuszniczymi i wydał trzy Waleczności na zdobycie twierdzy. Ukończenie zadań wstępnych zbiegło się z odzyskaniem 2 nadziei i pozycją Froda w Południowym Ithilien. |
| 9 | 4 | Frodo przeszedł do Minas Morgul za 2 Ostrożności. Na miejscu nie było kości poszukiwania. W dobraniu pojawiła się czwarta Odporność. |
| 10 | 4 | Frodo zapłacił Ostrożność za przejście na płaskowyż Gorgoroth i ponownie dotarł bez kości poszukiwania. Gollum odzyskał kartę Ostrożności potrzebną na dalszą drogę. |
| 11 | 4 | Frodo wydał jedną Ostrożność na szlak na Górę Przeznaczenia i jedną na uniknięcie poszukiwania po wejściu. Po dobraniu miał pięć Odporności i dwie Przyjaźnie. |
| 12 | 3 | Bot wydał pięć Odporności. Założenie Pierścienia kosztowało 1 nadziei i obniżyło finał z siedmiu do pięciu kości. Pomoc Sama za dwie Przyjaźnie anulowała dwa wyniki utraty nadziei. |

### Które ryzyka przesądzały o wyniku

- **Wyjście z przystani w turze 3 było błędem oceny.** Za ruchem stał
  zwykły cel pomocy przy Umbarze. Bot znał 7 Nazgûli w Eriadorze,
  a mimo to wybierał podróż. Poza przystanią siedem kości przy czterech
  punktach nadziei dawało 50% ryzyka przegranej przed przerzutami.
  Wydanie do dwóch posiadanych Odporności na przerzucanie niekorzystnych
  wyników obniżałoby to ryzyko do około 25,4%, kosztem zasobów potrzebnych
  w finale. Wypadły trzy wyniki utraty nadziei, więc bot zachował Odporność
  i skończył poszukiwanie z jednym punktem nadziei.
- **Szlak i płatność w turze 5 były świadomym wyborem.** Bot mógł już opłacić
  przejście do Dol Amroth. Kierunek opuszczał krainę z 9 Nazgûlami.
  Na miejscu ryzyko poszukiwania wynosiło zero. Równolegle Aragorn miał
  opłacony szlak potrzebny do uruchomienia Przysięgi.
- **Pelargir dał nadzieję i umożliwił dalsze zadania.** Cel ataku
  wynikał z jawnego stanu po Przysiędze. Tempo rozstrzygnięcia
  zależało od dwóch rzutów. Galadriela zadała potrzebne pięć strat
  Cieniowi w dwóch akcjach.
- **Dary od elfów zabezpieczyły piątą Odporność w terminie.** Po zmianie
  wyłącznie żetonu z Odporności na Przyjaźń Frodo dotarł na Górę
  Przeznaczenia z czterema Odpornościami. Akcja finału w tej partii
  już się nie pojawiła.
- **Finał miał margines.** Z Pomocą Sama gracz wchodził w finał z dwoma
  Przyjaźniami. W modelu samego poszukiwania ryzyko porażki po założeniu
  Pierścienia wynosiło 1/32, a przy siedmiu kościach bez zakładania 1/16.
  Faktyczny wynik obu powtórek był wygraną. Wyłączenie Pomocy Sama
  na oryginalnym rzucie również pozostawiało wygraną przy 1 nadziei.
- **Losowanie dało czas.** Do końca partii nastąpiło tylko jedno Mroczne
  niebo, w turze 1. Frodo między Dol Amroth a płaskowyżem Gorgoroth
  przechodził przez kolejne miejsca bez kości poszukiwania. Piąta
  Odporność pojawiła się w dobraniu w turze 11.

## Partia dwuosobowa 24153

Czerwony gracz miał Aragorna i Gimliego. Biały miał Gandalfa oraz
Froda i Sama. Gandalf domknął Balroga w turze 2. Aragorn uruchomił Przysięgę
w turze 3 i zdobył Umbar w turze 5. Oczyszczenie Gondoru w turze 7
domknęło zadania wstępne. W tej chwili Frodo był w Pelargirze,
a jego gracz miał tylko jedną Odporność.

Frodo ponownie skorzystał z przejścia przez Dol Amroth, tym razem w turze 4.
Na Górę Przeznaczenia wszedł w turze 10. Dar dał jedną Odporność, lecz na
początku tury 11 gracz Froda miał dopiero trzy. Cała Drużyna miała już
pięć Odporności w turze 10. Wspólna suma i zasoby gracza Froda to różne
warunki. Piąta Odporność u Froda pojawiła się po dobraniu w turze 16,
a akcja finału stała się dostępna w turze 18.

W finale było 2 nadziei i 1 Przyjaźń oraz 7 kości poszukiwania. Wypadły
dwa wyniki utraty nadziei. Jedna Przyjaźń anulowała jeden z nich, więc
Drużyna wygrała z 1 nadziei. Powtórzenie tej jednej odpowiedzi jako pas
pozostawiło identyczny rzut i zakończyło się przegraną.

## Powtórki pojedynczych decyzji

Każdą partię odtworzono od zwykłego przygotowania gry. Zmieniano jedną
odpowiedź w legalnym oknie silnika. Późniejsze decyzje znów wybierał
`campaign`. Zmiana liczby rzutów może przestawić dalsze losowania,
więc wynik powtórki jest skutkiem całego alternatywnego przebiegu.

| Partia | Zmieniona decyzja | Wynik |
|---|---|---|
| 12000 | Tura 2, wzięcie Lembasów zamiast Odporności z Przewidywania Elronda | Wygrana w turze 12 przy 3 nadziei |
| 12000 | Tura 2, zaniechanie wzięcia karty z Przewidywania Elronda | Wygrana w turze 13 przy 3 nadziei |
| 12000 | Tura 3, pozostanie w Szarych Przystaniach | Uniknięto straty 3 nadziei w tej turze. Bot wybrał podobny objazd w turze 4, przez co nie zdążył dojść do Góry Przeznaczenia. Przegrana w turze 16. |
| 12000 | Tura 6, Przyjaźń zamiast Odporności z Darów od elfów | Przegrana w turze 15 bez zaoferowanej akcji finału |
| 12000 | Tura 12, pozostawienie Pierścienia bez zakładania | Wygrana przy 3 nadziei |
| 12000 | Tura 12, pas na Pomocy Sama | Wygrana przy 1 nadziei |
| 24153 | Tura 18, pas na Pomocy Sama | Przegrana na tym samym rzucie |

## Przełożenie na strategię

`route_guard` ocenia ryzyko poszukiwania przed wyborem podróży Froda.
Na odtworzeniu 12000 odrzuca wyjście z Szarych Przystani do Ered Luin
i czeka na dwie Przyjaźnie do przejścia do Dol Amroth. W piątej turze
Aragorn realizuje pełny blok działań przed ruchem Froda. Plan robi
rezerwę Waleczności dla bohatera kierowanego do zdobycia twierdzy.
W odmianie bez tej rezerwy bot odrzucił jedną z trzech potrzebnych
Waleczności przy limicie ręki. Z rezerwą ponownie zdobył Umbar w ósmej
turze. Zmieniony przebieg przesunął oczyszczenie Gondoru do tury 14,
co uniemożliwiło dokończenie trasy Froda przed końcem partii.

Dla gry wieloosobowej `route_guard` ocenia miejsca spotkania do Więzi
według regionu jawnej karty Odporności i drogi obu bohaterów. Może wysłać
drugiego bohatera gracza Froda po kartę. W odtworzeniu 24153 Gandalf
ruszył na takie spotkanie. Piąta Odporność przyszła wcześniej z dobrania,
więc udane odtworzenie finału nie świadczy o korzyści z tej wymiany.

Najważniejszy dalszy cel to wspólne planowanie **Pelargiru, Umbaru
i drogi Froda** w jednej osi czasu. Wymaga porównania kolejności
ataków i transportów z kosztem zwłoki, rozmieszczeniem zasobów oraz
dostępnymi blokami akcji. Szczególną wagę mają decyzje, które ograniczają
czekanie Froda z pełną ekspozycją na poszukiwanie.

Surowe przebiegi są w `/workspace/work/campaign-win-12000.jsonl`
oraz `/workspace/work/campaign-win-24153.jsonl`. Powtórki pojedynczych
decyzji mają nazwy zaczynające się od `replay-12000-` i `replay-24153-`.

## Kolejne pełne wyniki

Na tych samych 240 rozdaniach dwuosobowych, od 24000 do 24239,
`campaign` wygrał raz, a `route_guard` trzy razy. Nowe wygrane padły
przy ziarnach 24116 i 24201. Średnia utrata nadziei liczona przez
silnik od poszukiwań spadła z 3,30 do 2,97 na partię. W osobnej
puli 240 partii jednoosobowych obie strategie miały zero wygranych.

W partii 24201 nowa strategia dała Aragornowi wykorzystać cały blok
w turze 3. Z Edoras przez Erech i Lamedon dotarł do Pelargiru. Gdy
zadania wstępne zakończyły się w turze 9, Frodo był w Południowym
Ithilien i miał trzy Odporności. Aragorn cofnął się do Pelargiru,
żeby spotkać się z Merrym i Pippinem. W turze 10 przez Więź przekazali
graczowi Froda kartę Odporności z Gondoru. Drużyna wygrała w turze 12
przy pięciu punktach nadziei. Wcześniejsza strategia przegrała to rozdanie
w dziewiątej turze. Różnice obejmowały więcej niż jedną decyzję,
więc porównanie potwierdza działanie całej zmiany w tym rozdaniu.

Przebiegi dwóch nowych zwycięstw są w plikach
`/workspace/work/route-guard-win-24116.jsonl` i
`/workspace/work/route-guard-win-24201.jsonl`.

W kolejnej puli 240 rozdań dwuosobowych, od 26400 do 26639, obie
strategie wygrały dwa razy na tych samych ziarnach. Na ziarnie 26460
`route_guard` wygrał w 10. turze, a `campaign` w 12. Łącznie w obu
porównaniach `route_guard` wygrał 5 z 480 partii, a `campaign`
3 z 480. Próby potwierdzają kolejne pełne wygrane i praktyczne działanie
nowych decyzji. Różnica dwóch wygranych jest zbyt mała, żeby ustalić
trwałą przewagę strategii.

## Trzy próby na partii 24201

Każda próba zaczyna się z tej samej partii dwuosobowej „Nie dopuśćcie
złego”, na poziomie początkującym. Porównanie sprawdza cały zapis do
decyzji wskazanej w tabeli. Późniejsze decyzje ponownie podejmuje
`route_guard`.

| Zmieniona decyzja | Co nastąpiło | Finał |
|---|---|---|
| Tura 9, pytanie 137. Aragorn jedzie z Umbaru do Harondoru. | W tej samej turze dociera do Pelargiru kosztem dodatkowej akcji. Więź następuje w turze 10 jak w partii odniesienia. | Wygrana, tura 12, 5 nadziei. |
| Tura 10, pytanie 153. Frodo rusza do Minas Morgul po pierwszej akcji Merry’ego i Pippina. | Frodo wykorzystuje cztery akcje i dociera przez Udûn i Barad-dûr na Górę Przeznaczenia w turze 10. W turze 11 Aragorn i Merry z Pippinem przekazują tę samą Odporność. Frodo ma wtedy wymagane pięć. | Wygrana, tura 12, 8 nadziei. |
| Tura 12, pytanie 184. Z Minas Morgul Frodo wybiera Udûn zamiast Płaskowyżu Gorgoroth. | Udûn jest puste, a w Mordorze nie ma Nazgûli. Frodo zachowuje dwie Ostrożności. Na kolejnym odcinku wydaje jedną na przejście, a drugą na uniknięcie poszukiwania w Barad-dûr. Na całej trasie w tej turze i przy niszczeniu Pierścienia nie rzuca kośćmi poszukiwania. | Wygrana, tura 12, 8 nadziei. |

W partii odniesienia Frodo miał pięć Odporności do końca tury 10.
Dotarł w turze 12 przez Płaskowyż Gorgoroth do Barad-dûr, gdzie
stracił dwa punkty nadziei, a potem jeszcze jeden punkt przy niszczeniu
Pierścienia. Próba z Udûn w turze 12 utrzymuje termin ruchu oraz
przekazania karty. Pokazuje, że w tym stanie zmiana samej trasy daje
ten sam wynik co wcześniejsze wyjście. Wcześniejsze wyjście daje też
zapas czasu na dojście, wymaga jednak dostarczenia Odporności później.
Przy wyborze drogi warto oceniać kolejne odcinki i poszukiwanie na
końcu tury oraz w finale. Wszystkie trzy próby dotyczą jednego rozdania.

## Plan wewnątrz Mordoru i pomiar porównawczy

`mordor_final` sam wybrał drogę przez Udûn w partii 24201. Strategie
rozegrały identyczny przebieg do tego pytania. W modelu dostępne
dojścia przez Udûn i Płaskowyż Gorgoroth mają jednakową szansę wygranej
w tej turze, a przy wygranej różnią się oczekiwaną nadzieją (8 wobec
6,5). Surowy wynik partii wyniósł 8 wobec 5. Ręczna zmiana i wybór AI
są osobnymi powtórkami w Kronice.

W trakcie kontroli stwierdzono, że `route_guard` przy pełnym dzienniku
brał dodatkowe ruchy pod uwagę przy przydzielaniu bloku czterech akcji.
Ocena najlepszej opcji każdego bohatera działa teraz także w serii
zbiorczej. Rejestry wcześniejszych pełnych powtórek pozostają
odtwarzalne. Poniżej podano pomiar po tej poprawce.

| Konfiguracja | Rozdania | Wszystkie zadania poza Pierścieniem | Podjęty finał | Wygrane `route_guard` / `mordor_final` |
|---|---:|---:|---:|---:|
| Nie dopuśćcie złego, dwóch graczy, początkujący, od 24000 | 240 | 126 | 4 | 3 / 3 |
| Nie dopuśćcie złego, solo, początkujący, od 14500 | 160 | 56 | 2 | 0 / 0 |
| Synowie namiestnika, dwóch graczy, heroiczny, od 31000 | 160 | 3 | 0 | 0 / 0 |
| Jeźdźcy Rohanu, trzech graczy, heroiczny, od 32000 | 160 | 6 | 0 | 0 / 0 |

W obu strategiach kończono pozostałe zadania i podejmowano finał
równie często. Trzy wygrane padły na tych samych ziarnach. W tych
próbach poprawa dotyczyła zapasu nadziei w 24201.

## Wyjście z Szarych Przystani

Z pierwszych 24 przegranych dwuosobowych partii z wszystkimi zadaniami
poza Pierścieniem żadna nie doprowadziła Froda na Górę Przeznaczenia.
W 14 gracz Froda miał w pewnym momencie po ukończeniu zadań pięć
Odporności. W 10 przypadkach Frodo był w Szarych Przystaniach w momencie
ukończenia ostatniego zadania. To celowo zawężona próba, wybrana według
kolejności ziaren z serii od 24000.

W partii 24004 po wejściu do Szarych Przystani AI wydało dwie Przyjaźnie
na Pomoc Sama. Przeprawa do Dol Amroth kosztowała dwie Przyjaźnie,
a do końca partii pozostałe legalne drogi nie wyprowadziły Froda
z przystani. Zachowanie obu Przyjaźni w tym samym oknie kosztowało
dwa punkty nadziei, otworzyło przeprawę w turze 6 i pozwoliło dotrzeć
do Udûn w turze 10. Partia nadal zakończyła się przegraną, w turze 13.
Osobno sprawdzono lądowe wyjście do Bree i Sarn Ford w turze 2 oraz do
Sarn Ford w turze 4. We wszystkich trzech próbach Frodo dotarł bliżej
Mordoru i żadna nie doprowadziła do finału.

Następny wariant powinien oceniać przed wejściem do przystani, czy po
poszukiwaniu zostaną symbole na planowany dalszy ruch. Rezerwę Przyjaźni
trzeba porównywać z ryzykiem bieżącej utraty nadziei. Miarą poprawy będzie
częstsze zaoferowanie finału na wspólnych rozdaniach. Surowe wyniki
i dzienniki są w `/workspace/work/plany-finalu`.

## AI sprawdza i opłaca przeprawę

Wariant `crossing_guard` ocenia po wejściu do przystani budżet dalszego
ruchu już przed wyborem akcji. Rozważa Pomoc Sama oraz kosztowne
ominięcie poszukiwania przez Ostrożność. Jeśli nie ma dostatecznej
szansy na rezerwę (75% w modelu) i przystań daje podobne ryzyko jak
obecne pole, kieruje Froda na inną drogę. Przy ujawnionym rzucie
zachowuje koszt przeprawy tylko wtedy, gdy nadzieja po stracie
osiąga ustalony próg. Są to parametry eksperymentu.

| Konfiguracja | Rozdania | Zadania bez Pierścienia `mordor_final` / `crossing_guard` | Podjęty finał | Wygrane |
|---|---:|---:|---:|---:|
| Nie dopuśćcie złego, dwóch graczy, początkujący, od 24000 | 240 | 126 / 124 | 4 / 5 | 3 / 3 |
| Nie dopuśćcie złego, dwóch graczy, początkujący, od 37500 | 240 | 113 / 110 | 2 / 2 | 0 / 0 |
| Nie dopuśćcie złego, solo, początkujący, od 14500 | 160 | 56 / 58 | 2 / 2 | 0 / 0 |
| Synowie namiestnika, dwóch graczy, heroiczny, od 31000 | 160 | 3 / 3 | 0 / 0 | 0 / 0 |
| Jeźdźcy Rohanu, trzech graczy, heroiczny, od 32000 | 160 | 6 / 6 | 0 / 0 | 0 / 0 |

Wspólne 960 rozdań dało te same trzy wygrane. Nowa strategia
podjęła finał dodatkowo w 24011. Żadna odpowiedź strategii
w pomiarze nie wymagała zastąpienia z powodu odrzucenia przez silnik.

W ustalonej wcześniej próbie 24 przegranych partii Frodo przeprawił się
z Szarych Przystani do Dol Amroth w 13 zamiast 11 partii i dotarł
na Górę Przeznaczenia w dwóch zamiast w żadnej. To celowo zawężona
próba tych samych rozdań, a nie oszacowanie efektu w grze.

- **24004.** Nowe AI samo zachowało dwie Przyjaźnie przy Pomocy Sama
  w turze 4 i przeprawiło się w turze 6. Do Udûn dotarło w turze 10.
  Skończyło się przegraną w turze 13, jak w poprzedniej ręcznej powtórce.
- **24011.** AI oceniło, że przed wejściem do Szarych Przystani ma tylko
  jedną Przyjaźń, więc skierowało Froda do Bree. Po ukończeniu pozostałych
  zadań Orły przeniosły Froda na Górę Przeznaczenia i sprowadziły do Mordoru
  siedmiu Nazgûli. Przed finałem Frodo miał pięć punktów nadziei, pięć
  Odporności i zero Przyjaźni. W finale siedem kości dało sześć wyników
  odbierających nadzieję. Śmierć nastąpiła po piątej stracie.
- **Dalsze powtórki 24011.** Zmiana celu Orłów na Minas Tirith, Osgiliath,
  Południowe Ithilien lub Minas Morgul zakończyła się przegraną bez
  akcji finału. Zachowanie dodatkowej Przyjaźni w limicie ręki poprawiło
  stan po pierwszym poszukiwaniu z pięciu do sześciu nadziei.
  Sześć strat w rzucie finałowym wystarczyło też wtedy.

Kolejnym porównaniem jest wartość całej sekwencji Orły, poszukiwanie po
lądowaniu i finał w kolejnej turze. Obecna ocena karty ma próg nadziei
i Przyjaźni, a efekt sprowadzenia Nazgûli rozlicza dopiero silnik.
Trzeba porównać ten plan z legalną trasą pieszą oraz kosztem dodatkowej tury.

## Obrona przystani w różnych scenariuszach

`haven_guard` dodaje do `crossing_guard` ocenę ataku na nadciągające
oddziały oraz wezwania obrońców zagrożonej przystani. Ocena korzysta
z jawnych oddziałów, Nazgûli i szlaków bitewnych. Różnica w punktach
procentowych dotyczy uproszczonego rozpatrzenia jednej bitwy pod
warunkiem, że wskazane oddziały Cienia dojdą do przystani.

Pełna macierz obejmowała 80 konfiguracji, w tym zadania losowe, od 1
do 5 graczy i wszystkie dopuszczone poziomy. Porównano po sześć rozdań
od ziarna 42200, czyli 480 na strategię. Obie strategie miały zero
wygranych i zero podjętych finałów. Zadania poprzedzające finał
ukończyły odpowiednio 17 i 18 razy. Dodatkowy komplet padł
w scenariuszu „Jeźdźcy Rohanu”.

Druga próba obejmowała 60 rozdań na konfigurację od ziarna 43700.

| Konfiguracja | Komplet zadań przed finałem | Punkty nadziei utracone wskutek upadku przystani |
|---|---:|---:|
| Pierwsza rozgrywka, standardowy, 3 graczy | 0 → 0 | 94 → 84 |
| Nie dopuśćcie złego, standardowy, 2 graczy | 28 → 29 | 131 → 120 |
| Jeźdźcy Rohanu, heroiczny, 3 graczy | 2 → 2 | 173 → 174 |
| Los elfów, heroiczny, 3 graczy | 0 → 0 | 173 → 181 |
| Synowie namiestnika, heroiczny, 2 graczy | 0 → 0 | 188 → 211 |
| Mali wielcy bohaterowie, legendarny, 3 graczy | 0 → 0 | 89 → 81 |

W obu strategiach podjęto jeden finał i nie odnotowano wygranych.
Sumy strat z przystani wyniosły 848 i 851 przy odpowiednio 3931
i 3934 turach. Obrona przystani pozostaje wariantem eksperymentalnym.

W powtórce 42203 (Rohan, heroiczny, 2 graczy) w 6. turze
Éomer zaatakował na Polach Gladden zamiast przenieść się do Carrock.
W tej turze Cień przejął dwie przystanie w obu przebiegach.
Dalsze wyniki bitwy i ruchy rozeszły się. Nowy wariant ukończył
cztery zadania przed Pierścieniem, a poprzedni dwa. W chwili wykonania
ostatniego zadania Frodo był przy Isengardzie. Oba przebiegi były
przegrane. Kronika zawiera porównanie od pierwszej zmiany decyzji.

W podstawowej macierzy najrzadziej wykonywane zadania to Wyzwanie
Sauronowi (1/60 w pierwszym scenariuszu), zadanie Éowiny polegające
na pokonaniu dwóch Nazgûli i oczyszczeniu Rohanu (2/60), sztandar
Arweny w Minas Tirith (0/60) oraz zdobycie Minas Morgul (2/60).
To różne warunki zadań. Warto testować, jak wcześniej przydzielać
bohaterów i opłacać transport, oraz mierzyć wykonanie każdego warunku.
Surowe wyniki są w `/workspace/work/przekroj`.

## Podróż Éomera bez wydania akcji

Przed wybraną zwykłą podróżą Éomera `rider_focus` włącza zdolność
„Jeździec Rohanu”, jeśli silnik ją oferuje. Miejsce docelowe
strategia ponownie wybiera z legalnego panelu podróży. Kontrola
42203 potwierdza przejście z Eastemnetu do Lasu Fangorn przy
identycznej liczbie wydanych akcji przed ruchem i po nim.

| Konfiguracja od ziarna 44900 | Rozdania | Ukończone „Bitwy éoredu” | Komplet zadań przed finałem |
|---|---:|---:|---:|
| Jeźdźcy Rohanu, heroiczny, 3 graczy | 90 | 18 → 35 | 3 → 2 |
| Jeźdźcy Rohanu, epicki, 2 graczy | 90 | 46 → 61 | 3 → 7 |
| Zadania losowe, heroiczny, 3 graczy | 90 | 2 → 2 w 15 partiach z tą kartą | 0 → 0 |

Żaden z wariantów nie podjął finału w tych seriach. W dziewięciu
partiach Rohanu, w których nowy wariant wykonał wszystkie zadania
przed Pierścieniem, Froda w chwili ukończenia ostatniego zadania
dzieliło jeszcze od czterech do siedmiu odcinków od Góry Przeznaczenia.
Tylko w trzech jego gracz miał już pięć Odporności. Wariant rozwiązuje
część problemu Éomera. Do wspólnego planu nadal potrzeba podejścia
Froda i zdobycia Odporności przed ukończeniem ostatniego zadania.

## Wspólne planowanie ostatnich zadań i finału

`final_sync` zaczyna przygotowania przy nadziei co najmniej 4
i najwyżej dwóch pozostałych zadaniach poprzedzających Pierścień.
Frodo szuka ruchu w stronę Mordoru z akceptowalnym ryzykiem i rezerwą
Odporności. Pozostali bohaterowie mogą umawiać spotkania po jawną
kartę Odporności. Ocena uwzględnia krainę karty, drogę obu postaci
i możliwość Rady Arweny. Silnik sprawdza każdą rzeczywistą Więź.
W tej wersji zarezerwowano też jedną Odporność u gracza, który ma
dwie Przyjaźnie i może zapłacić za zadanie Théodena. Spotkanie nie
może ściągać Froda wstecz przed domknięciem zadań.

Miarą gotowości jest stan po nagrodzie za ostatnie z pozostałych
zadań. Liczymy partie, w których gracz Froda ma już pięć Odporności
i Frodo jest najwyżej cztery odcinki od Góry Przeznaczenia.
Licznik odcinków mierzy najkrótszy szlak na mapie. Osobno liczymy
zaoferowaną i wykonaną akcję finałową.

| Konfiguracja | Rozdania | Komplet zadań `rider_focus` → `final_sync` | Gotowość po ostatnim zadaniu | Finały | Wygrane |
|---|---:|---:|---:|---:|---:|
| Jeźdźcy Rohanu, heroiczny, 3 graczy, od 44900 | 90 | 2 → 1 | 0 → 0 | 0 → 0 | 0 → 0 |
| Jeźdźcy Rohanu, epicki, 2 graczy, od 44900 | 90 | 7 → 6 | 0 → 2 | 0 → 0 | 0 → 0 |
| Nie dopuśćcie złego, początkujący, 2 graczy, od 45500 | 160 | 72 → 70 | 4 → 3 | 3 → 0 | 2 → 0 |
| Los elfów, heroiczny, 3 graczy, od 45800 | 100 | 0 → 0 | 0 → 0 | 0 → 0 | 0 → 0 |
| Synowie namiestnika, heroiczny, 2 graczy, od 45900 | 100 | 1 → 0 | 1 → 0 | 0 → 0 | 0 → 0 |
| Pierwsza rozgrywka, standardowy, 3 graczy, od 46000 | 100 | 0 → 0 | 0 → 0 | 0 → 0 | 0 → 0 |

Na wspólnych 90 rozdaniach epickiego Rohanu sam wcześniejszy ruch
(`final_staging`) dał gotowość 3 razy, a samo wcześniejsze spotkanie
(`final_meeting`) raz. Na 160 rozdaniach „Nie dopuśćcie złego” sam
ruch dał 0 finałów i 0 wygranych, a samo spotkanie dało jeden finał
i jedną wygraną. W partii 45513 wspólny wariant w 5. turze wysłał
Froda z Dol Amroth do Pelargiru przy czterech punktach nadziei.
Strategia bazowa wykonała wtedy Przygotowania ze Wsparciem Elronda
i wygrała z jednym punktem nadziei. W partii 45576 wcześniejsze
spotkanie pociągnęło Froda do Południowego Ithilien zamiast ruchu
ochronnego do Umbaru. Straty obejmują cały przebieg po zmianie decyzji.

Sprawdzono także dwa warianty, które chronią bieżący przydział akcji.
`final_spare` używa wcześniejszego ruchu lub spotkania wyłącznie
w oknie, w którym dotychczasowe AI zakończyłoby akcje. Na 440
wspólnych rozdaniach w czterech konfiguracjach odtworzył te same trzy
finały i dwa zwycięstwa. W partii 24201 Aragorn rozpoczął przygotowanie
spotkania w 7. turze, a sama Więź nastąpiła w 10. turze, jak wcześniej.

`final_escort` dopina Froda do już wybranej podróży innego bohatera,
jeśli zwykły odcinek przybliża go do celu i na miejscu wypada
zero kości poszukiwania. Gracz Froda wyraża zgodę, gdy silnik
o nią prosi. Na 350 wspólnych rozdaniach w trzech konfiguracjach
wariant odtworzył te same trzy finały i dwa zwycięstwa. W epickim
Rohanie pojedyncza dodatkowa partia spełniła warunek gotowości.
Powtórka 44940 pokazuje, jak Éomer zabrał Froda z Dunlandu do
Brodów Isenu bez wydawania akcji Froda. Partia była przegrana.

Wyniki uzasadniają dalsze porównywanie rzeczywistej gotowości
i liczby podjętych finałów. Najpierw warto rozwiązać konflikt
między ruchem i Wsparciem Elronda w partii 45513 oraz osłoną
Froda w partii 45576. Wcześniejszy ruch rozpatrywany w oderwaniu
od tych korzyści nie zwiększył liczby zwycięstw. Surowe przebiegi
i zestawienia są w `/workspace/work/synchronizacja`.

## Wcześniejsza podróż i koszt rezygnacji z innej akcji

`final_tradeoff` porównuje ruch Froda z akcją wybraną przez
`final_spare`. Porównanie dopuszcza zmianę zwykłej podróży Froda na
krótszy odcinek bez opłaty i z zerem kości. Gdy w grę wchodzi podróż
drugiego bohatera, ruch Froda może ją poprzedzić, jeśli silnik pokazuje
ten sam przydział akcji dla drugiej postaci. Po ruchu Froda AI ponownie
sprawdza, czy odłożona podróż nadal jest dostępna. `final_waypoint`
sprawdza dodatkowo drogę do bieżącego celu, na przykład Minas Tirith.
Jeżeli koszt dalszej drogi do tego celu rośnie, zachowuje pierwotny ruch.

Na 740 wspólnych rozdaniach w sześciu konfiguracjach wyniki były
następujące. Gotowość po ostatnim zadaniu oznacza pięć Odporności
i co najwyżej cztery odcinki od Góry Przeznaczenia.

| Strategia | Komplet zadań przed Pierścieniem | Gotowość | Podjęte finały | Wygrane |
|---|---:|---:|---:|---:|
| `final_spare` | 194 | 9 | 5 | 2 |
| `final_tradeoff` | 200 | 14 | 5 | 3 |
| `final_waypoint` | 197 | 12 | 5 | 2 |

W partii 45513 AI zachowało Przygotowania ze Wsparciem Elronda mimo
dostępnej drogi do Pelargiru przy zerze kości. Partia zakończyła się
wygraną. W partii 47130 odwrócono kolejność dwóch ruchów. Frodo odbył
podróż do Brodów Isenu, a Gollum zachował cztery akcje i jeszcze w tej
samej turze ruszył do Umbaru. Partia zakończyła się przegraną.

W partii 45572 zmiana jednej odpowiedzi w 9. turze zmieniła wynik
z porażki w 18. turze na wygraną w 19. turze z dwoma punktami nadziei.
Frodo wybrał drogę z Edoras do Eastemnetu, po czym od razu wrócił
do Edoras. Minas Tirith osiągnął w 11. turze zamiast w 9. turze.
Alternatywa polegająca na zakończeniu akcji w Edoras także dała
wygraną. Finału w świeżej partii 47122 zabrakło po podobnym zjeździe
z drogi przez Eastemnet. Uwzględnienie bieżącego celu przywróciło
finał w tej partii. Oba warianty prowadziły w niej do porażki.
Na 390 świeżych rozdaniach oba warianty zakończyły serię bez wygranej.

W chwili rozpatrzenia ruchu do Eastemnetu w 45572 na planszy było
38 oddziałów Cienia w 12 lokacjach. Siedem stało w Bliskim Haradzie,
sześć w Dagorladzie, pięć na Płaskowyżu Gorgoroth i cztery w Drúwaith
Iaur. W zasobach było 10 oddziałów. Największa liczba po fazie cienia
w tej partii wyniosła 43. Nazgûle zliczono osobno według krainy.

## Ostrożność w podróży Froda i liczebność Cienia

Według instrukcji z pola docelowego liczy się oddziały Cienia,
a z całej krainy docelowej Nazgûle. Obowiązuje limit siedmiu kości.
Silnik uwzględnia zdolność Przewodnik Golluma. Przy zerze kości
AI zachowuje Ostrożność. Koszt szlaku rozpatruje osobno. Jeśli gracz
wykonujący podróż może opłacić i szlak, i jeden symbol Ostrożności,
wydanie tego symbolu pozwala ominąć podróżne poszukiwanie.

`frodo_stealth` wcześniej wydaje Ostrożność, gdy model ocenia co najmniej
5% ryzyka wyczerpania nadziei lub spodziewaną stratę przynajmniej jednej
nadziei przy stanie najwyżej 4. Wydaje ją także przy przynajmniej trzech
kościach i spodziewanej stracie co najmniej 0,65 nadziei, gdy po opłaceniu
bieżącego szlaku i przed wydaniem symbolu na poszukiwanie gracz ma jeszcze
przynajmniej minimalny koszt szlaków do Góry Przeznaczenia w Ostrożności.
`frodo_caution` dodatkowo odrzuca
przed finałem zwykły odcinek o powyższym wysokim ryzyku, gdy po opłaceniu
szlaku brakuje Ostrożności. Progi dotyczą strategii. W finałowej części
trasy działa wcześniejsze planowanie dojścia do Góry.

| Strategia | Wydano Ostrożność w podróży | Pominięte kości z opcji rzutu | Komplet zadań przed Pierścieniem | Podjęte finały | Wygrane |
|---|---:|---:|---:|---:|---:|
| `final_spare` | 367 | 1391 | 182 | 7 | 3 |
| `frodo_stealth` | 443 | 1693 | 190 | 9 | 4 |
| `frodo_caution` | 452 | 1745 | 195 | 8 | 4 |

Każda strategia rozegrała te same 650 rozdań, z czego 490 nowych.
Konfiguracje obejmowały scenariusze Nie dopuśćcie złego, Jeźdźcy Rohanu,
Los elfów i Synowie namiestnika. W trzech scenariuszach heroicznych
wszystkie trzy strategie zakończyły serie bez podjętego finału.
W nowej serii 200 rozdań Nie dopuśćcie złego liczba zwycięstw wzrosła
z jednego do dwóch w obu wariantach. Samo częstsze wydawanie Ostrożności
dało w tej serii sześć finałów. Dodatkowe ograniczenie ruchu dało pięć.

W partii 47885 pierwsza różnica nastąpiła w 2. turze przy czterech
punktach nadziei. Frodo odbył podróż do Szarych Przystani. Strategia
bazowa wybrała trzy kości, a `frodo_stealth` zapłacił jedną Ostrożność.
Powtórka zmieniająca tylko tę odpowiedź w strategii bazowej odtworzyła
wygraną w 14. turze z trzema punktami nadziei. W bazie sam ten rzut
nie odebrał nadziei w przystani. Przywołał jednego Nazgûla, a przebiegi
rozjechały się dalej w partii. Pojedyncza powtórka pokazuje skutki wyboru
w tym rozdaniu. Wynik serii nadal zależy od nielicznych finałów.

W 740 partiach bazowych z poprzedniego pomiaru mediana szczytowej
liczby oddziałów Cienia na mapie wynosiła 38,5–44 zależnie od
konfiguracji. Zasoby Cienia wyczerpały się przynajmniej raz w 140
partiach. Zestawienie obejmuje stan w toku partii i uwzględnia całą
pulę 48 oddziałów. Najwyższa mediana była w Synach namiestnika.
Surowe zestawienia serii są w `/workspace/work/koszt-akcji`.
