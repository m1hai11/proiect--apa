# CasinoLab

CasinoLab este un proiect educațional care simulează ruleta europeană, blackjack și sloturi cu trei role. Aplicația păstrează profiluri locale, solduri virtuale, istoricul rundelor și statistici. Include un laborator pentru compararea a trei algoritmi de sortare.

Fiecare profil începe cu **1 000 de credite virtuale**. Nu există depuneri, retrageri, conturi online sau bani reali.

## Pornire

Deschide prin dublu clic **CasinoLab.app**, din acest dosar. Alternativ, deschide **Porneste CasinoLab.command**; acesta pornește aplicația și o compilează dacă executabilul lipsește.

Versiunea livrată este o aplicație **macOS pentru Apple Silicon arm64**. Interfața folosește AppKit prin Objective-C++, iar regulile jocurilor, contabilitatea și algoritmii sunt scrise în C++17. Codul motorului este separat de interfață și poate fi adaptat altor platforme. **Nu este inclusă o interfață pentru Windows sau Linux.**

La prima pornire este creat profilul „Jucător 1”; ulterior este reluat profilul salvat. Butonul **+**, din dreapta sus, creează un profil nou. Din lista alăturată poți selecta profilul activ. Profilurile sunt locale și nu folosesc parole.

Pagina inițială este **Lobby**, cu acces la toate cele trei jocuri. Dacă există o mână de blackjack neîncheiată, aplicația deschide direct masa pentru continuarea ei.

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

## Interfața interactivă

Interfața folosește suprafețe antracit, accente discrete de auriu și roșu închis, contururi fine și colțuri puțin rotunjite. Cărțile păstrează fețe albe lizibile și verso negru, iar rolele au fundal întunecat. Butoanele și jetoanele reacționează la trecerea cursorului și la apăsare.

În **Lobby**, cele trei carduri deschid Ruleta europeană, Blackjack și Golden Seven · sloturi. Filtrele **Toate jocurile**, **Jocuri de masă** și **Sloturi** restrâng selecția afișată. Secțiunile **Jucate recent** și **Cele mai jucate de tine** sunt calculate din rundele finalizate ale profilului activ. **Private Lounge** afișează profilul local și legătura către istoric; denumirea este un element vizual, fără abonament sau acces plătit.

Fereastra poate fi redimensionată. La lățimi mici, meniul lateral se restrânge la pictograme, cardurile din lobby se reașază, iar comenzile jocului apar sub masă, cu derulare verticală. Schimbarea paginilor folosește o scurtă tranziție de estompare, dezactivată când macOS are activată opțiunea **Reduce Motion**.

- **Ruletă:** apasă direct un număr de pe masă sau una dintre zonele Roșu, Negru, Par și Impar. Jetonul afișează miza și se deplasează către noua selecție, sincronizată cu panoul de pariere. Panoul arată plata totală posibilă pentru pariul ales. Sub masă apar ultimele zece rezultate reale ale profilului; un clic pe un număr îl selectează pentru următorul pariu, fără să pornească rotirea. Este permis un singur pariu pe rundă; numărul rezultat este evidențiat separat după oprirea roții.
- **Miză:** jetoanele de **1, 5, 10, 25 și 100** aleg valoarea totală a mizei, fără a aduna jetoane succesive. Poți scrie și o valoare proprie. Butonul **½** înjumătățește miza, rotunjind în jos, până la minimum un credit; **2×** o dublează în limita soldului și a plafonului de un milion de credite. Comenzile mizei sunt blocate în timpul unei mâini active de blackjack.
- **Blackjack:** masa indică momentul în care dealerul împarte și momentul în care este rândul tău. După încheierea mâinii, butonul **O mână nouă** permite reluarea jocului cu miza selectată.
- **Sloturi:** maneta din dreapta rolelor pornește aceeași rotire ca butonul principal. Poți apăsa maneta sau o poți trage în jos și elibera în interiorul controlului; eliberarea în afară anulează gestul. Fiecare gest pornește cel mult o rundă. Tabelul de plăți afișează sumele în credite pentru miza aleasă.
- **Rezultat:** panoul de deasupra mesei afișează câștigul sau pierderea netă, împreună cu miza și plata totală. După o rundă nouă cu profit apare o scurtă animație cu monede și suma netă câștigată. Soldul și rezultatul net trec treptat la valorile finale. O pereche la sloturi este prezentată drept **miză returnată**, cu rezultat net zero; nu declanșează celebrarea. Conturul auriu al rolelor semnalează un câștig net.
- **Sunet:** butonul din partea de sus activează sau oprește efectele scurte pentru selecții, pornirea animației, oprirea succesivă a rolelor și câștiguri. Sunetul este oprit la fiecare pornire a aplicației; alegerea se păstrează pe durata sesiunii curente.

**Comenzi rapide:** pe o pagină de joc, **Spațiu** pornește rotirea sau împarte cărțile unei mâini noi; la blackjack, **H** cere încă o carte și **S** încheie acțiunile jucătorului. Când un buton are focus, Spațiu păstrează acțiunea acelui buton. În câmpurile de text tastele rămân disponibile pentru editare. Acțiunile de joc sunt blocate pe durata animației, iar bara de progres indică desfășurarea ei.

Opțiunea macOS **Reduce Motion** elimină deplasarea automată a jetonului și a manetei, numărarea animată a soldului și particulele de câștig. Animația de rezultat este înlocuită cu un mesaj scurt, static.

Animațiile ruletei, împărțirii cărților și rolelor rămân sincronizate cu rezultatul calculat de motor. Elementele vizuale și sonore nu modifică regulile, plățile sau probabilitățile.

## Animațiile jocurilor

- **Ruletă:** roata și bila se rotesc în sensuri opuse, încetinesc și se opresc cu numărul câștigător în dreptul indicatorului auriu.
- **Blackjack:** cărțile pleacă din pachet și se împart pe rând. Cărțile noi se întorc în timpul împărțirii, iar cartea ascunsă a dealerului este dezvăluită înainte de completarea mâinii sale.
- **Sloturi:** simbolurile se derulează vertical, iar cele trei role încetinesc și se opresc succesiv.

Pe durata animației, miza, acțiunile de joc, navigarea și schimbarea profilului sunt temporar blocate, pentru a preveni pariurile duble. Soldul și rezultatul final se actualizează la sfârșitul animației. După împărțirea cărților, o mână de blackjack încă activă permite din nou consultarea istoricului și a statisticilor.

Animațiile prezintă rezultatele calculate de motor; nu produc extrageri suplimentare și nu schimbă probabilitățile jocurilor. Starea este salvată înainte de începerea animației. Dacă închizi aplicația în acest interval, la redeschidere vezi rezultatul salvat sau poți continua mâna activă, fără o nouă debitare a mizei.

## Istoric și statistici

**Istoric** afișează rundele finalizate ale profilului activ. Poți filtra jocul, căuta un ID de rundă și exporta în CSV istoricul tuturor profilurilor. Pentru căutare, **Binary Search** este selectat implicit; lista alăturată permite alegerea metodei **Arbore AVL**. Ambele metode găsesc aceeași înregistrare, iar interfața afișează numai runde ale profilului activ. Dublu clic pe o rundă deschide detaliile complete. Coloanele disting miza, plata totală, rezultatul net și soldul de după rundă. Exportul include și data în UTC.

Binary Search este implementat explicit în C++ în `binarySearchRounds`, apelat prin `Casino::findRoundBinary`. Caută ID-ul în vectorul istoricului, ordonat strict crescător, înjumătățind intervalul la fiecare pas: timp **O(log n)** și spațiu auxiliar **O(1)**. ID-urile sunt adăugate în ordine, iar încărcarea verifică această condiție; căutarea nu copiază și nu sortează istoricul. `Casino::findRound` păstrează separat căutarea prin indexul AVL.

**Statistici** prezintă victoriile, pierderile, egalitățile și totalurile profilului. O victorie înseamnă plată mai mare decât miza; o pereche la sloturi este egalitate. Clasamentul ordonează profilurile după rezultatul net cumulat al rundelor finalizate. La egalitate, ID-ul mai mic apare primul.

## Laboratorul de algoritmi

În secțiunea **Algoritmi**, apasă **Rulează experimentul**. Sunt comparate implementări proprii pentru Insertion Sort, Merge Sort și Heap Sort, pe aceleași date sintetice. Experimentul folosește trei dimensiuni, trei distribuții și cinci repetări cronometrate. Raportează mediana timpilor și numărul comparațiilor, măsurat separat. Nu modifică soldurile, istoricul sau generatorul jocurilor.

Metoda și analiza sunt explicate în [docs/ALGORITMI.md](docs/ALGORITMI.md). Dosarul `experiments` conține o rulare inclusă cu proiectul. O nouă rulare poate produce alți timpi, în funcție de calculator și de sarcina sistemului.

## Păstrarea datelor

Aplicația salvează automat după acțiunile care modifică starea și la închidere, în fișierul **data/casino.state**, aflat lângă `CasinoLab.app`. Fișierul conține profilurile, istoricul, starea generatorului aleator și eventuala mână de blackjack activă.

Păstrează întregul dosar al proiectului când îl muți sau faci o copie. **Nu șterge dosarul `data` dacă vrei să păstrezi progresul.** Pentru o copie de siguranță, închide aplicația și copiază `data/casino.state`. Este preferabil ca proiectul să se afle într-un dosar în care ai drept de scriere, cum este dosarul tău Documents.

La încărcare sunt verificate suma de control, structura și coerența soldurilor cu istoricul. Dacă fișierul nu poate fi încărcat, aplicația păstrează fișierul existent și raportează eroarea. Suma de control detectează deteriorarea accidentală; nu este semnătură criptografică și nu protejează împotriva modificării intenționate de către cineva care are acces la fișier.

## Compilare și teste

Aplicația deja compilată poate fi pornită direct. Pentru recompilare sunt necesare instrumentele Apple Command Line Tools sau Xcode, cu `clang++`, `make` și SDK-ul macOS. Sunt folosite Cocoa și QuartzCore, incluse în macOS; nu sunt necesare biblioteci suplimentare instalate separat.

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

Testele verifică regulile și plățile, conservarea soldurilor, limitele mizelor, decontarea unică la blackjack, Binary Search și căutarea AVL, izolarea profilurilor, salvarea și reluarea sesiunii, respingerea salvărilor inconsistente, exportul CSV și corectitudinea sortărilor. Binary Search este verificat inclusiv pe istoric gol, chei absente, valori extreme și după adăugări sau încărcare. Testele de sortare trebuie compilate fără `-DNDEBUG`, deoarece folosesc `assert`.

## Fișierele proiectului

| Fișier sau dosar | Conținut |
|---|---|
| `include/casino.hpp` | Interfața publică a motorului C++ și entitățile principale |
| `src/casino.cpp` | Reguli, solduri, MT19937, Fisher–Yates, Binary Search, arbore AVL, salvare și export |
| `src/main.mm` | Interfața grafică macOS, secvențele animațiilor și blocarea temporară a comenzilor |
| `src/CasinoStyle.h`, `src/CasinoStyle.mm` | Stilul vizual, butoane, jetoane, panoul rezultatului, cardurile `CasinoGameTile` și ilustrația `CasinoHeroArtwork` din lobby |
| `src/RouletteWheel.h`, `src/RouletteWheel.mm` | Desenarea și animarea roții și bilei ruletei |
| `src/RouletteBettingBoard.h`, `src/RouletteBettingBoard.mm` | Masa interactivă pentru alegerea pariului la ruletă |
| `src/CardSlotViews.h`, `src/CardSlotViews.mm` | Role cu derulare verticală și cărți cu animație de întoarcere |
| `src/CasinoSlotLever.h`, `src/CasinoSlotLever.mm` | Maneta sloturilor: click, tragere și desenarea poziției, fără modificarea regulilor jocului |
| `include/benchmarks.hpp`, `src/benchmarks.cpp` | Cele trei sortări și metodologia experimentului |
| `src/benchmark_main.cpp` | Executabil separat pentru experimente |
| `tests/` | Verificări automate ale motorului și algoritmilor |
| `experiments/` | Rezultate experimentale și configurația rulării incluse |
| `docs/PROIECT.md` | Documentația proiectului în format text editabil |
| `docs/ALGORITMI.md` | Analiza algoritmilor și a experimentelor |
| `output/Proiect_CasinoLab.docx` | Raportul proiectului în format Word |
| `Makefile` | Comenzile de compilare, verificare și experimentare |
| `data/casino.state` | Datele sesiunii, create automat la utilizare |

Pentru prezentare, arată câte o rundă din fiecare joc, urmărește schimbarea soldului în istoric, creează un al doilea profil și rulează experimentul. Caută apoi același ID folosind pe rând Binary Search și Arbore AVL. Explică diferența: Binary Search înjumătățește un interval din vectorul ordonat, iar AVL parcurge un arbore binar de căutare echilibrat. Proiectul implementează distinct ambele metode; experimentul comparativ rămâne dedicat celor trei sortări.
