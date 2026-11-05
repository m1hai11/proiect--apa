# Sistem interactiv de simulare a jocurilor de cazinou

**CasinoLab Raport de proiect**

Departamentul Ingineria Software

Programul de studii Securitate Informațională

Echipa: Breabin Alexandru, SI-252; Mărgineanu Mihai, SI-252; Ursu Daniel, SI-251.

Data raportului: 5 noiembrie 2026.

## 1 Rezumat

CasinoLab este o aplicație desktop educațională care simulează ruleta europeană, blackjackul și un joc cu trei role. Fiecare profil primește 1.000 de credite virtuale. Aplicația păstrează rezultatele rundelor, actualizează bugetul și prezintă statistici și un clasament local. Nu există depuneri, retrageri, conturi online sau utilizare de bani reali.

Proiectul urmărește două rezultate: un simulator cu reguli verificabile și o demonstrație a modului în care algoritmii și structurile de date influențează funcționarea sa. Motorul este scris în C++17, iar interfața pentru macOS folosește AppKit prin Objective-C++. Experimentele compară Insertion Sort, Merge Sort și Heap Sort pe aceleași date numerice. Separarea motorului de interfață permite testarea regulilor fără a deschide ferestrele aplicației.

Raportul descrie problema, alegerile de proiectare, regulile jocurilor, experimentele și verificările. Tabelele de plăți reprezintă regulile acestei implementări; alte variante comerciale ale jocurilor pot utiliza reguli diferite.

## 2 Problema și obiectivele proiectului

Propunerea inițială identifică nevoia unui mediu simplu în care mecanismele jocurilor să poată fi urmărite împreună cu istoricul mizelor și al câștigurilor. În acest proiect, problema este formulată ca o cerință educațională: utilizatorul trebuie să poată explica de unde provine fiecare modificare a soldului și cum a fost determinat rezultatul unei runde. Afirmația generală că aplicațiile existente sunt prea complexe nu este tratată drept concluzie de piață, deoarece nu a fost realizat un studiu cu utilizatori.

Obiectivele concrete sunt implementarea celor trei jocuri, administrarea profilurilor locale, păstrarea unui istoric coerent, utilizarea explicită a structurilor de date din temă și măsurarea a trei algoritmi pentru aceeași problemă. Corectitudinea este evaluată prin teste deterministe și relații contabile, iar performanța prin măsurători repetate.

Două formulări din propunere necesită precizare. Căutarea binară este un algoritm aplicat unei secvențe ordonate, în timp ce BST desemnează un arbore binar de căutare. Implementarea folosește un AVL, adică un BST echilibrat, pentru indexarea istoricului. De asemenea, Fisher–Yates amestecă pachetul de cărți; rolele sloturilor sunt extrase independent, deoarece același simbol trebuie să poată apărea de mai multe ori.

### 2 1 Repere din aplicații existente

Au fost analizate descrierile și documentațiile publice ale unor aplicații desktop cu reguli de joc explicite. Acestea sunt repere de organizare a interfeței și a informației, nu produse echivalente unui cazinou și nici obiectul unei evaluări comparative de performanță.

| Aplicație | Caracteristică documentată | Relevanță pentru CasinoLab |
| --- | --- | --- |
| Aisleriot | Colecție de peste 80 de jocuri solitaire, cu interacțiune prin mouse, tastatură sau trackpad [1] | Selecția clară între mai multe jocuri într-o singură aplicație |
| KPatience | Reguli publicate pe variante și un rezolvitor pentru multe jocuri [2] | Separarea regulilor de acțiunile disponibile în interfață |
| PySolFC | Colecție de solitaire cu statistici, indicii și demonstrații [3] | Afișarea progresului și a rezultatelor într-un context educațional |

Aceste repere susțin alegerea unei interfețe comune pentru jocuri și a unei secțiuni dedicate rezultatelor. CasinoLab adaugă o contabilitate uniformă a mizelor și un laborator de algoritmi. Concluzia privește direcția de proiectare; nu afirmă că cele trei aplicații ar avea interfețe neclare.

### 2 2 Cerințe și criterii de acceptare

| Cod | Cerință | Criteriu verificabil |
| --- | --- | --- |
| F1 | Profiluri locale | Un profil nou pornește cu 1.000 de credite și are statistici proprii |
| F2 | Trei jocuri | Ruleta, blackjackul și sloturile aplică regulile din capitolul 4 |
| F3 | Validarea mizei | Miza este pozitivă, întreagă în credite și nu depășește soldul |
| F4 | Istoric și căutare | Fiecare rundă finalizată primește un ID unic și poate fi găsită prin index |
| F5 | Statistici și clasament | Totalurile rezultă din rundele încheiate ale profilurilor locale |
| F6 | Persistență și export | Starea poate fi salvată și reluată; istoricul poate fi exportat CSV |
| F7 | Experiment comparativ | Trei sortări primesc aceleași intrări și produc rezultate validate |

Motorul trebuie să funcționeze independent de interfață, să reprezinte sumele prin numere întregi și să respingă operațiile incompatibile cu o rundă activă. Interfața livrată vizează macOS; portarea pe Windows sau Linux necesită un strat grafic separat.

## 3 Arhitectura și modelul datelor

Aplicația are trei părți: interfața desktop, motorul de simulare și modulul experimental. Interfața colectează acțiunile utilizatorului și afișează starea. Motorul validează mizele, execută regulile și înregistrează rezultatele. Modulul experimental generează seturi de date și măsoară algoritmii fără a modifica bugetele jucătorilor.

Clasa `Casino` deține starea sesiunii și oferă operații precum `playRoulette`, `playSlots`, `startBlackjack`, `hit` și `stand`. Structurile `Player`, `Round`, `Card` și `BlackjackState` modelează datele domeniului. Funcțiile de calcul al plăților sunt separate și pot fi testate direct. Organizarea orientată pe obiecte se bazează pe încapsularea stării și a operațiilor și pe compoziția entităților.

| Entitate | Date principale | Rol |
| --- | --- | --- |
| Player | ID, nume, sold, runde, victorii, pierderi, egalități, mize și plăți cumulate | Situația unui profil local |
| Round | ID, profil, joc, detalii, moment, miză, plată, sold final | Înregistrarea unei runde încheiate |
| Card | Rang și suită | Identificarea unei cărți din pachet |
| BlackjackState | Cărțile ambelor părți, miză, plată, stare și mesaj | Runda de blackjack aflată în curs sau încheiată |
| Result | Algoritm, distribuție, dimensiune, timp median și comparații | Rezultatul unui caz experimental |

Un profil poate avea mai multe runde; fiecare rundă aparține unui singur profil. O sesiune conține mai multe profiluri, dar un singur profil este activ. Blocarea schimbării profilului în timpul blackjackului împiedică asocierea mizei unui jucător cu rezultatul altuia.

### 3 1 Structuri de date

| Structură | Utilizare în proiect | Cost relevant |
| --- | --- | --- |
| vector | Profiluri, istoric, pachet și mâini de cărți | Acces prin indice O(1); adăugare la final O(1) amortizat |
| list | ID-urile ultimelor 20 de runde | Inserare și eliminare la capete O(1) |
| Arbore AVL | Index ID rundă → poziție în istoric | Căutare și inserare O(log n) |
| unordered_map | ID profil → poziție în vector | Acces O(1) în medie; O(p) în cazul defavorabil |
| priority_queue | Ordonarea profilurilor în clasament | Inserare/extragere O(log p) |

Aici n reprezintă numărul rundelor și p numărul profilurilor. AVL păstrează în fiecare nod diferența de înălțime a subarborilor în intervalul −1…1, folosind rotații după inserare [4]. Această alegere este necesară deoarece ID-urile istoricului cresc; într-un BST neechilibrat, inserarea lor ar produce un lanț. Vectorul rămâne sursa înregistrărilor, iar arborele păstrează doar indicele și ID-ul.

### 3 2 Fluxul unei runde

Fluxul normal este selectarea jocului, citirea și validarea mizei, generarea rezultatului, calcularea plății și înregistrarea rundei. Motorul actualizează soldul și statisticile împreună cu istoricul. O încercare invalidă se oprește înainte de modificarea soldului.

Blackjackul are mai multe etape. Miza este rezervată la început, apoi utilizatorul cere o carte sau se oprește. La finalizare se adaugă numai plata, pentru a evita scăderea dublă a mizei. În această perioadă nu pot fi începute alte jocuri. Salvarea include starea generatorului și a mâinii active, astfel încât reluarea sesiunii să păstreze runda începută.

## 4 Reguli și calculul bugetului

Sumele sunt reprezentate prin `std::int64_t`, în sutimi de credit. Un credit are 100 de unități, iar soldul inițial este 100.000 de unități. Mizele sunt între 1 și 1.000.000 de credite și nu pot depăși soldul. Se introduc în credite întregi, astfel încât plata de 3:2 pentru blackjack poate fi calculată exact. Reprezentarea evită erorile de rotunjire ale numerelor în virgulă mobilă.

Pentru o rundă cu sold inițial S, miză M și plată totală P se aplică relațiile:

**S final = S − M + P**

**Profitul rundei = P − M**

Plata include miza restituită. De exemplu, la o miză de 10 credite, o plată de 20 înseamnă profit de 10, nu de 20. O rundă este câștigată dacă P > M, pierdută dacă P < M și neutră dacă P = M. Procentul victoriilor nu este echivalent cu randamentul financiar al sesiunii.

### 4 1 Ruleta europeană

Rezultatul este un număr întreg uniform din intervalul 0–36. Pariurile disponibile sunt număr exact, roșu, negru, par și impar. Zero este verde și pierde toate pariurile pe culoare sau paritate, inclusiv „par”.

| Pariu câștigător | Plată totală | Profit net |
| --- | --- | --- |
| Număr exact | 36 × M | 35 × M |
| Roșu sau negru | 2 × M | M |
| Par sau impar | 2 × M | M |
| Pariu pierdut | 0 | −M |

Un număr exact câștigă în 1 din cele 37 de rezultate; o culoare sau paritate în 18 din 37. În ambele cazuri, plata medie teoretică este 36/37 din miză, aproximativ 97,297%. Diferența de 1/37, aproximativ 2,703%, explică de ce o generare uniformă nu face profitul mediu al jucătorului egal cu zero.

### 4 2 Blackjack

La începutul fiecărei runde este creat și amestecat un pachet de 52 de cărți. Cărțile 2–10 au valoarea rangului, figurile au valoarea 10, iar asul valorează 11 sau 1 pentru a evita depășirea lui 21. Jucătorul poate cere o carte sau se poate opri. Dealerul cere cărți până la cel puțin 17 și se oprește inclusiv la soft 17, adică un 17 care conține un as evaluat la 11.

Un blackjack natural este format din exact două cărți cu totalul 21. El plătește 2,5 × M, adică un profit de 1,5 × M. O victorie obișnuită plătește 2 × M, egalitatea restituie M, iar pierderea plătește zero. Două blackjackuri naturale produc egalitate. Depășirea lui 21 pierde runda. Versiunea curentă nu include împărțirea perechilor, dublarea mizei sau asigurare.

Nu se atribuie un procent fix de returnare blackjackului: acesta depinde de regulile complete și de deciziile jucătorului. Proiectul verifică regulile implementate, fără să pretindă că a evaluat o strategie optimă.

### 4 3 Sloturi

Fiecare dintre cele trei role extrage independent unul dintre cinci simboluri echiprobabile. Simbolul 7 are indicele 4. Sunt posibile 5³ = 125 combinații ordonate, fiecare cu aceeași probabilitate în modelul matematic.

| Combinație | Număr de combinații | Plată totală |
| --- | --- | --- |
| Trei simboluri 7 | 1 | 20 × M |
| Trei simboluri identice diferite de 7 | 4 | 10 × M |
| Exact două simboluri identice | 60 | M |
| Toate simbolurile diferite | 60 | 0 |

Perechile sunt numărate prin 5 alegeri pentru simbolul repetat, 4 pentru simbolul diferit și 3 poziții pentru acesta: 5 × 4 × 3 = 60. Plata medie raportată la miză este (20 + 4 × 10 + 60 × 1) / 125 = 120/125 = 96%. Această valoare descrie media teoretică pe termen lung, nu rezultatul garantat al unei sesiuni.

## 5 Algoritmii utilizați

### 5 1 Randomizarea

Motorul utilizează `std::mt19937`, implementarea Mersenne Twister disponibilă în biblioteca standard C++. Generatorul produce o secvență deterministă pornind de la starea inițială, ceea ce permite repetarea testelor. Pentru alegerile discrete se folosesc distribuții uniforme, iar generatorul nu este reinițializat la fiecare rundă. Documentația autorilor prezintă MT drept generator pentru simulări și precizează că nu este sigur criptografic în forma sa obișnuită [5].

Fisher–Yates parcurge pachetul de la ultima poziție spre prima. La poziția i, selectează uniform j din intervalul 0…i și interschimbă cărțile i și j. Algoritmul efectuează un număr liniar de pași și folosește spațiu auxiliar constant [6]. Schimburile păstrează exact cărțile inițiale. Uniformitatea distribuției permutărilor depinde de alegerea uniformă a fiecărui indice.

Același seed și aceeași succesiune de apeluri reproduc comportamentul în aceeași implementare. Nu se promite identitate între implementări diferite ale distribuțiilor bibliotecii standard. Proiectul nu efectuează o certificare statistică sau criptografică a generatorului.

### 5 2 Sortarea și căutarea

Insertion Sort extinde succesiv o porțiune ordonată, deplasând elementele mai mari [9]. Merge Sort împarte datele, sortează subsecvențele și le interclasează. Heap Sort construiește un heap și mută succesiv maximul în capătul secvenței [10]. Merge Sort are cost Θ(n log n) [7]; alegerea între algoritmi depinde și de memoria auxiliară și de distribuția intrării.

| Algoritm | Caz favorabil | Caz mediu | Caz defavorabil | Memorie auxiliară |
| --- | --- | --- | --- | --- |
| Insertion Sort | O(n) | O(n²) | O(n²) | O(1) |
| Merge Sort | O(n log n) | O(n log n) | O(n log n) | O(n) |
| Heap Sort | O(n log n) | O(n log n) | O(n log n) | O(1) |

Tabelul descrie variantele clasice implementate; memoria de intrare nu este inclusă. Căutarea rundelor folosește arborele AVL. Clasamentul ordonează profilurile după profitul net, cu ID-ul drept criteriu la egalitate, și utilizează o coadă de priorități, iar sortările experimentale operează pe valori numerice care modelează profiturile rundelor. Astfel, comparația este făcută pentru aceeași problemă și pe aceeași reprezentare.

## 6 Experimentul de performanță

### 6 1 Metodă

Experimentul folosește dimensiunile 250, 1.000 și 4.000 și trei distribuții: aleatoare, crescătoare și descrescătoare. Fiecare algoritm primește o copie a aceleiași intrări. Seed-ul este 42. Pentru fiecare combinație sunt efectuate o încălzire necronometrată și cinci măsurători, iar valoarea raportată este mediana duratelor în microsecunde.

Generarea datelor, copierea intrării și validarea ieșirii sunt ținute în afara intervalului cronometrat. Rezultatul este comparat cu o sortare de referință. Alocarea bufferului intern al Merge Sort rămâne inclusă în timp, iar ordinea algoritmilor se rotește între repetări. Numărul comparațiilor dintre chei se obține într-o rulare separată, pentru ca instrumentarea să nu modifice timpii măsurați. Datele sunt sintetice și nu provin din istoricul unei persoane.

### 6 2 Rezultate măsurate

Rularea a fost efectuată la 4 noiembrie 2026, pe macOS 26.6.2, arhitectură arm64, cu Apple clang 21.0.0 și opțiunile `-std=c++17 -O2 -Wall -Wextra -Wpedantic`. Fișierul `experiments/benchmark_results.csv` conține toate cele 27 de combinații. Tabelul prezintă dimensiunea 4.000; configurația completă este păstrată în `experiments/CONFIGURATIE.txt`.

| Distribuție | Algoritm | Mediană în µs | Comparații |
| --- | --- | --- | --- |
| Aleator | Insertion Sort | 2852,292 | 4 042 082 |
| Aleator | Merge Sort | 216,791 | 42 838 |
| Aleator | Heap Sort | 148,375 | 83 537 |
| Ordonat | Insertion Sort | 2,708 | 3 999 |
| Ordonat | Merge Sort | 105,708 | 23 728 |
| Ordonat | Heap Sort | 96,125 | 86 594 |
| Invers | Insertion Sort | 3245,083 | 7 998 000 |
| Invers | Merge Sort | 81,459 | 24 179 |
| Invers | Heap Sort | 74,958 | 80 151 |

<!-- BENCHMARK_CHART -->

Pentru date aleatoare, creșterea de la 1.000 la 4.000 de elemente a multiplicat numărul comparațiilor de aproximativ 16,49 ori la Insertion Sort, 4,91 ori la Merge Sort și 4,95 ori la Heap Sort. Pe intrare ordonată, Insertion Sort a efectuat exact 3.999 de comparații și a avut timpul minim dintre cele trei variante, pentru n = 4.000.

Pe date aleatoare cu 4.000 de elemente, Heap Sort a fost mai rapid decât Merge Sort în această rulare, deși a făcut mai multe comparații. Numărul comparațiilor nu măsoară toate costurile: accesul la memorie, mutările și alocările contribuie la durata totală.

### 6 3 Interpretare și limite

Măsurătorile trebuie interpretate împreună cu numărul comparațiilor. Pentru Insertion Sort, intrarea crescătoare evită deplasările lungi, în timp ce intrarea invers ordonată apropie comportamentul de costul pătratic. Merge Sort și Heap Sort limitează creșterea asimptotică, dar pot avea constante diferite.

Un calculator ocupat, compilatorul, nivelul optimizării, memoria cache și rezoluția ceasului pot modifica duratele. Mediana reduce efectul unor variații izolate, fără a elimina toate sursele de zgomot. Experimentul susține explicația teoretică; nu demonstrează singur o complexitate și nu stabilește un câștigător universal.

## 7 Verificarea sistemului

Verificarea urmărește regulile observabile și invarianta soldului. Funcțiile pure de plată sunt testate separat de interfață, iar scenariile de sesiune verifică legătura dintre sold, statistici și istoric. Pentru sloturi poate fi enumerat întregul spațiu de 125 de combinații; pentru ruletă, toate cele 37 de rezultate.

Rularea motorului a trecut 6.337 de verificări. Aceleași teste au trecut și cu AddressSanitizer și UndefinedBehaviorSanitizer. Modulul experimental a trecut 567 de verificări ale rezultatelor de sortare, plus verificări pentru contoare, repetabilitate, timpi finiți și erori de export. Numerele de verificări includ aserțiuni repetate pe seturi de date; nu reprezintă 6.337 de scenarii independente.

| Zonă verificată | Probe executate | Rezultat |
| --- | --- | --- |
| Ruletă și sloturi | Toate cele 1.369 de perechi număr ales–rezultat; pariurile externe; 125 de combinații ale rolelor | Trecut |
| Buget și istoric | 500 de runde, ecuația soldului, statisticile, căutarea AVL și separarea profilurilor | Trecut |
| Blackjack | Ași multipli, naturale, egalitate, depășire, soft 17, rezervarea mizei și acțiuni repetate | Trecut |
| Persistență | Reluarea mâinii și generatorului, reconstruirea indexului, respingerea coruperii, a soldurilor inconsistente și a plăților imposibile pentru regulile jocului | Trecut |
| Export | Câmpuri CSV cu virgule și ghilimele; neutralizarea numelor interpretate ca formule | Trecut |
| Sortări | Secvențe vide, un element, duplicate, valori negative, extreme și intrări generate | Trecut |

Testele sunt păstrate în `tests/test_casino.cpp` și `tests/test_benchmarks.cpp`. Enumerarea spațiului de rezultate confirmă tabelul de plăți, dar nu înlocuiește un test statistic al întregului generator pseudoaleator. Au fost respinse și salvări cu sumă de control recalculată și evidență contabilă coerentă, dar cu plăți imposibile pentru jocul declarat. Refuzul a păstrat sesiunea și starea generatorului. Verificarea dinamică a memoriei acoperă traseele executate de teste.

Verificarea manuală a interfeței a confirmat afișarea celor trei jocuri și respingerea unei mize zero fără modificarea soldului. O pierdere la ruletă a scăzut soldul cu miza, iar o pereche la sloturi a restituit miza fără profit. O mână de blackjack a fost închisă și reluată cu aceleași cărți și același sold rezervat; finalizarea a înregistrat o singură rundă.

Istoricul a afișat cele trei runde încheiate, iar căutarea după ID a identificat runda de sloturi. Statisticile au corespuns celor două pierderi și unei runde neutre: 30 de credite mizate, 10 plătite și un profit net de −20. Laboratorul grafic a afișat toate cele 27 de rezultate ale experimentului fără a modifica soldul jucătorului.

## 8 Utilizare și limite

Utilizatorul pornește aplicația, selectează sau creează un profil și alege jocul. Înainte de rundă citește regula plății și introduce o miză. După finalizare, rezultatul și noul sold pot fi confruntate cu istoricul. Secțiunea de experimente execută comparația algoritmilor separat de jocuri.

Interfața folosește controale AppKit, biblioteca Apple pentru interfețe grafice macOS [8]. Motorul C++17 este separat de această integrare, însă executabilul grafic livrat nu este o aplicație Windows sau Linux. Pentru o portare ar fi necesară adaptarea interfeței și repetarea verificărilor pe sistemul respectiv.

Profilurile sunt locale și nu reprezintă conturi autentificate. Fișierul de salvare și exporturile nu sunt un registru financiar și nu au protecție împotriva modificării deliberate de către proprietarul calculatorului. Persistența este destinată reluării demonstrației. Salvarea utilizează un fișier temporar și înlocuirea celui final; o sumă de control FNV-1a pe 64 de biți detectează coruperi accidentale, fără a oferi autenticitate criptografică. Încărcarea verifică înregistrările și reconstruiește soldurile și statisticile înainte de a adopta starea. Limitele configurate sunt 100.000 de runde și 10.000 de profiluri. Aplicația nu implementează servicii online, plăți reale sau funcții de administrare comercială.

## 9 Concluzii

CasinoLab transformă propunerea într-un proiect care leagă reguli de joc, evidența bugetului și studierea algoritmilor. Aceeași formulă contabilă este aplicată tuturor jocurilor, iar istoricul permite verificarea rezultatului fiecărei runde. Structurile de date au roluri distincte: vectorul păstrează înregistrările, AVL oferă căutare ordonată, tabelul hash identifică profilurile, lista păstrează activitatea recentă și heap-ul susține clasamentul.

Comparația celor trei sortări face vizibilă dependența performanței de dimensiune și de ordonarea inițială. Extinderile utile sunt o interfață portabilă, validarea pe mai multe calculatoare și analiza strategiilor de blackjack. Acestea presupun teste noi și trebuie prezentate separat de funcțiile implementate în versiunea curentă.

## Bibliografie

[1] GNOME. Aisleriot, depozitul oficial oglindit. https://github.com/GNOME/aisleriot

[2] KDE. KPatience și manualul aplicației. https://apps.kde.org/kpat/ ; https://docs.kde.org/stable_kf6/en/kpat/kpat/index.html

[3] PySolFC. PySol Fan Club Edition, pagina proiectului. https://pysolfc.sourceforge.io/

[4] Paul E. Black, NIST. AVL tree, Dictionary of Algorithms and Data Structures. https://xlinux.nist.gov/dads/HTML/avltree.html

[5] Makoto Matsumoto și Takuji Nishimura. Mersenne Twister Home Page. https://www.math.sci.hiroshima-u.ac.jp/m-mat/MT/emt.html

[6] NIST. Fisher–Yates shuffle, Dictionary of Algorithms and Data Structures. https://xlinux.nist.gov/dads/HTML/fisherYatesShuffle.html

[7] Paul E. Black, NIST. Merge sort, Dictionary of Algorithms and Data Structures. https://xlinux.nist.gov/dads/HTML/mergesort.html

[8] Apple. AppKit, documentația dezvoltatorului. https://developer.apple.com/documentation/appkit

[9] Paul E. Black, NIST. Insertion sort, Dictionary of Algorithms and Data Structures. https://xlinux.nist.gov/dads/HTML/insertionSort.html

[10] Paul E. Black, NIST. Heapsort, Dictionary of Algorithms and Data Structures. https://xlinux.nist.gov/dads/HTML/heapSort.html

Sursele online au fost consultate la 4 și 5 noiembrie 2026. Cerințele inițiale provin din propunerea de proiect a echipei SI-252 și SI-251. Detaliile regulilor și limitele versiunii sunt documentate împreună cu implementarea CasinoLab.
