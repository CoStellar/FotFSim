# Wybrane zwycięskie przebiegi

CSV zapisują stan nadziei i pozycję Froda na początku każdej tury.
Wynik końcowy jest podany w tabeli. Dane pochodzą z archiwalnych
symulacji z różnymi strategiami i opisują poszczególne partie.

| Ziarno | Przebieg | Nadzieja po finale |
| ---: | --- | ---: |
| [12000](12000.csv) | Partia solo. Po ukończeniu zadań Frodo przeszedł do Mordoru przez Minas Morgul. Pomoc Sama ograniczyła straty podczas finałowego poszukiwania. | 3 |
| [24153](24153.csv) | Partia dwuosobowa. Frodo dotarł przed finałem na Górę Przeznaczenia i zakończył grę w 18. turze. | 1 |
| [24201](24201.csv) | Partia dwuosobowa. Po ukończeniu przygotowań w Ithilien Frodo wszedł do Mordoru przez Minas Morgul. Finał nastąpił w 12. turze. | 5 |
| [126343](126343.csv) | Strategia `public_forecast` zachowała Orły do fazy akcji Froda w 15. turze. Lot i próba zniszczenia Pierścienia odbyły się w tej samej turze. | 2 |

W rozdaniu 126343 strategia `hero_order` zagrała Orły przed pierwszą kartą
Cienia w 14. turze. Rozpoczęła finał z 2 punktami nadziei i przegrała.
Strategia `public_forecast` rozpoczęła finał z 7 punktami nadziei i wygrała.
To porównanie dwóch przebiegów, które służy analizie momentu lotu.

Raporty HTML otwierają się lokalnie w przeglądarce
[cztery wygrane](przebiegi.html) i [porównanie Orłów](orly.html).

## Zestawienia zbiorcze

- [Jawna prognoza i moment lotu Orłów](serie/jawna-prognoza.csv)
- [Planowanie wydatków akcji w turze](serie/plan-tury.csv)
- [Kolejność akcji bohaterów](serie/kolejnosc-akcji.csv)
- [Kolejność akcji przy potwierdzonych trasach](serie/potwierdzone-trasy.csv)
- [Zmiana losowania w talii](serie/losowosc-talii.csv)
