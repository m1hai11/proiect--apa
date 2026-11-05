# CasinoLab

CasinoLab este un proiect educațional care simulează ruleta europeană, blackjack și sloturi cu trei role. Aplicația păstrează profiluri locale, solduri virtuale, istoricul rundelor și statistici. Include un laborator pentru compararea a trei algoritmi de sortare.

Fiecare profil începe cu **1 000 de credite virtuale**. Nu există depuneri, retrageri, conturi online sau bani reali.

## Pornire

Deschide prin dublu clic **CasinoLab.app**, din acest dosar. Alternativ, deschide **Porneste CasinoLab.command**; acesta pornește aplicația și o compilează dacă executabilul lipsește.

Versiunea livrată este o aplicație **macOS pentru Apple Silicon arm64**. Interfața folosește AppKit prin Objective-C++, iar regulile jocurilor, contabilitatea și algoritmii sunt scrise în C++17. Codul motorului este separat de interfață și poate fi adaptat altor platforme. **Nu este inclusă o interfață pentru Windows sau Linux.**

Aplicația se deschide cu profilul „Jucător 1”. Butonul **+**, din dreapta sus, creează un profil nou. Din lista alăturată poți selecta profilul activ. Profilurile sunt locale și nu folosesc parole.

## Jocuri și plăți

Miza este un număr întreg pozitiv de credite, nu poate depăși soldul și este limitată la 1 000 000 de credite pe rundă. Soldurile pot avea două zecimale, pentru plata exactă a blackjackului natural.

**Plata totală include miza returnată.** Formula unei runde finalizate este:

```text
sold nou = sold vechi − miză + plată totală
rezultat net = plată totală − miză
```

La blackjack, miza este rezervată când începe mâna. Decontarea finală adaugă plata o singură dată.

| Joc | Rezultat | Plată totală |
|---|---|---:|
| Ruletă | Număr exact, inclusiv 0 | 36 × miza |
| Ruletă | Roșu, negru, par sau impar | 2 × miza |
| Ruletă | Orice pariu pierdut | 0 |
| Blackjack | Victorie obișnuită | 2 × miza |
| Blackjack | Blackjack natural al jucătorului, fără natural al dealerului | 2,5 × miza |
| Blackjack | Egalitate, inclusiv două mâini naturale | 1 × miza |
| Blackjack | Pierdere | 0 |
| Sloturi | Trei simboluri 7 | 20 × miza |
| Sloturi | Oricare altă triplă | 10 × miza |
| Sloturi | Exact o pereche | 1 × miza |
| Sloturi | Trei simboluri distincte | 0 |

Ruleta folosește numerele 0–36. Zero pierde pariurile pe culoare și paritate.

Blackjack folosește un pachet nou de 52 de cărți, amestecat la fiecare mână. Asul valorează 1 sau 11, după caz. Dealerul se oprește la 17, inclusiv soft 17. Sunt disponibile acțiunile „Mai ia o carte” și „Mă opresc”; nu sunt implementate split, double sau asigurare. La 21, jocul finalizează automat acțiunile dealerului. Un blackjack natural se verifică imediat după împărțirea cărților.

Cât timp o mână de blackjack este activă, nu poți schimba profilul sau începe alt joc. Poți consulta istoricul, statisticile și laboratorul de algoritmi. Închiderea normală a aplicației salvează mâna pentru reluare.

Sloturile extrag independent câte un simbol pentru fiecare rolă, dintre cinci simboluri echiprobabile. Cele 125 de combinații posibile dau o rată teoretică de returnare de 96%; aceasta nu prezice rezultatul unei sesiuni.

## Istoric și statistici

**Istoric** afișează rundele finalizate ale profilului activ. Poți filtra jocul, căuta un ID de rundă și exporta în CSV istoricul tuturor profilurilor. Dublu clic pe o rundă deschide detaliile complete. Coloanele disting miza, plata totală, rezultatul net și soldul de după rundă. Exportul include și data în UTC.

**Statistici** prezintă victoriile, pierderile, egalitățile și totalurile profilului. O victorie înseamnă plată mai mare decât miza; o pereche la sloturi este egalitate. Clasamentul ordonează profilurile după rezultatul net cumulat al rundelor finalizate. La egalitate, ID-ul mai mic apare primul.

## Laboratorul de algoritmi

În secțiunea **Algoritmi**, apasă **Rulează experimentul**. Sunt comparate implementări proprii pentru Insertion Sort, Merge Sort și Heap Sort, pe aceleași date sintetice. Experimentul folosește trei dimensiuni, trei distribuții și cinci repetări cronometrate. Raportează mediana timpilor și numărul comparațiilor, măsurat separat. Nu modifică soldurile, istoricul sau generatorul jocurilor.

Metoda și analiza sunt explicate în [docs/ALGORITMI.md](docs/ALGORITMI.md). Dosarul `experiments` conține o rulare inclusă cu proiectul. O nouă rulare poate produce alți timpi, în funcție de calculator și de sarcina sistemului.

## Păstrarea datelor

Aplicația salvează automat după acțiunile care modifică starea și la închidere, în fișierul **data/casino.state**, aflat lângă `CasinoLab.app`. Fișierul conține profilurile, istoricul, starea generatorului aleator și eventuala mână de blackjack activă.

Păstrează întregul dosar al proiectului când îl muți sau faci o copie. **Nu șterge dosarul `data` dacă vrei să păstrezi progresul.** Pentru o copie de siguranță, închide aplicația și copiază `data/casino.state`. Este preferabil ca proiectul să se afle într-un dosar în care ai drept de scriere, cum este dosarul tău Documents.

La încărcare sunt verificate suma de control, structura și coerența soldurilor cu istoricul. Dacă fișierul nu poate fi încărcat, aplicația păstrează fișierul existent și raportează eroarea. Suma de control detectează deteriorarea accidentală; nu este semnătură criptografică și nu protejează împotriva modificării intenționate de către cineva care are acces la fișier.

## Compilare și teste

Aplicația deja compilată poate fi pornită direct. Pentru recompilare sunt necesare instrumentele Apple Command Line Tools sau Xcode, cu `clang++`, `make` și SDK-ul macOS. Nu sunt necesare biblioteci suplimentare instalate separat.

Deschide Terminal în acest dosar și folosește:

```sh
make app
make test
make benchmark
```

- `make app` compilează aplicația grafică.
- `make test` execută verificările motorului și algoritmilor.
- `make benchmark` recalculează experimentele și actualizează `experiments/benchmark_results.csv`.
- `make clean` elimină executabilele și fișierele de compilare; păstrează dosarul `data` și documentația.

Testele verifică regulile și plățile, conservarea soldurilor, limitele mizelor, decontarea unică la blackjack, căutarea în arbore, izolarea profilurilor, salvarea și reluarea sesiunii, respingerea salvărilor inconsistente, exportul CSV și corectitudinea sortărilor. Testele de sortare trebuie compilate fără `-DNDEBUG`, deoarece folosesc `assert`.

## Fișierele proiectului

| Fișier sau dosar | Conținut |
|---|---|
| `include/casino.hpp` | Interfața publică a motorului C++ și entitățile principale |
| `src/casino.cpp` | Reguli, solduri, MT19937, Fisher–Yates, arbore AVL, salvare și export |
| `src/main.mm` | Interfața grafică macOS în Objective-C++ și AppKit |
| `include/benchmarks.hpp`, `src/benchmarks.cpp` | Cele trei sortări și metodologia experimentului |
| `src/benchmark_main.cpp` | Executabil separat pentru experimente |
| `tests/` | Verificări automate ale motorului și algoritmilor |
| `experiments/` | Rezultate experimentale și configurația rulării incluse |
| `docs/PROIECT.md` | Documentația proiectului în format text editabil |
| `docs/ALGORITMI.md` | Analiza algoritmilor și a experimentelor |
| `output/Proiect_CasinoLab.docx` | Raportul proiectului în format Word |
| `Makefile` | Comenzile de compilare, verificare și experimentare |
| `data/casino.state` | Datele sesiunii, create automat la utilizare |

Pentru prezentare, arată câte o rundă din fiecare joc, urmărește schimbarea soldului în istoric, creează un al doilea profil și rulează experimentul. Explică apoi diferența dintre căutarea binară într-un vector sortat și arborele binar de căutare: proiectul folosește un arbore AVL, o variantă echilibrată de BST, pentru indexarea rundelor după ID.
