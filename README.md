# FotFSim

Nieoficjalne laboratorium do testów i porównywania strategii w grze planszowej
*The Lord of the Rings: Fate of the Fellowship* (*Władca Pierścieni: Los Drużyny Pierścienia*).
Projekt powstał wyłącznie w celach testowych i badawczych.

## Prawa do gry

Wszelkie prawa do oryginalnej gry *Fate of the Fellowship*, jej nazwy, instrukcji,
planszy, ilustracji, kart, postaci oraz pozostałych materiałów należą do
właściwych właścicieli praw. Grę zaprojektował Matt Leacock i wydało Z-Man Games.
To niezależny projekt fanowski. Publikacja kodu badawczego i wyników nie udziela
żadnych praw do gry ani do materiałów jej właścicieli.

W repozytorium znajdują się skrypty badawcze, testy, raporty i zrzuty wykresów
opracowanych na podstawie przebiegów symulacji. Pliki gry oraz pakiet i silnik
zewnętrznego moda pozostają w źródłach ich właścicieli. Obliczenia wymagają własnej,
legalnie pozyskanej kopii zgodnego pakietu przekazanej jako plik lokalny.

## Wybrane przebiegi

| Ziarno | Gracze | Strategia | Tura finału | Nadzieja po wygranej |
| ---: | ---: | --- | ---: | ---: |
| 12000 | 1 | campaign | 12 | 3 |
| 24153 | 2 | campaign | 18 | 1 |
| 24201 | 2 | route_guard | 12 | 5 |
| 126343 | 2 | public_forecast | 15 | 2 |

Wszystkie cztery wygrane odbyły się na poziomie wprowadzającym w scenariuszu
„Nie dopuśćcie złego”. To wybrane przykłady. Zestawienie i przebiegi tur są
dostępne w [raporcie](wyniki/README.md).

![Zrzut raportu z przebiegami czterech wygranych](zrzuty/zwycieskie-przebiegi.png)

![Zrzut porównania decyzji o Orłach na tym samym rozdaniu](zrzuty/porownanie-orlow.png)

## Uruchomienie badań

Potrzebne są Python 3.12+, `texlua` oraz lokalna kopia zgodnego pakietu moda.
Sprawdzana wersja to [Fully Automated [BETA] w Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3840490293).
Ścieżka `TTS_WORKSHOP` wskazuje plik, który masz już lokalnie.

```sh
export TTS_WORKSHOP='/ścieżka/do/własnej/kopii/workshop.upload'

python3 badania_tts/study.py --workshop "$TTS_WORKSHOP" \
  --scenario keep_the_darkness_at_bay --difficulty introductory \
  --players 2 --seed 126343 --policy public_forecast --trace --budget

python3 -m unittest discover -s badania_tts -p 'test_*.py'
```

Dalsze informacje znajdują się w [audycie mechanik](badania_tts/AUDYT_MECHANIK.md)
i [analizie decyzji](badania_tts/ANALIZA_ZWYCIESTW.md).
