# Compararea algoritmilor de sortare

Experimentul compară trei implementări proprii în C++17 pentru aceeași problemă: ordonarea crescătoare a rezultatelor nete ale unor runde sintetice. Valorile sunt întregi semnați pe 64 de biți, asemenea diferenței dintre plata unei runde și miza sa. Seturile sintetice permit creșterea controlată a dimensiunii fără a modifica istoricul sau soldurile jucătorilor.

## Algoritmii implementați

| Algoritm | Caz favorabil | Caz mediu pe date aleatoare | Caz nefavorabil | Memorie auxiliară | Stabilitate |
|---|---:|---:|---:|---:|---|
| Insertion Sort | O(n) | O(n²) | O(n²) | O(1) | Stabil |
| Merge Sort | O(n log n) | O(n log n) | O(n log n) | O(n) | Stabil |
| Heap Sort | O(n log n), limită superioară | O(n log n) | O(n log n) | O(1) | Nestabil |

Insertion Sort deplasează elementele mai mari decât cheia curentă și inserează cheia la poziția potrivită. Pe intrare deja ordonată, implementarea face exact n − 1 comparații între chei. Pe intrare strict descrescătoare, face n(n − 1)/2 comparații. Aceste numere caracterizează direct implementarea din proiect. Definiția algoritmului și limita pătratică sunt descrise în [NIST DADS — Insertion Sort](https://xlinux.nist.gov/dads/HTML/insertionSort.html).

Merge Sort împarte intervalul în jumătăți, le sortează recursiv și interclasează rezultatele. Implementarea alocă un singur vector auxiliar pentru întreaga sortare; alegerea elementului din stânga la egalitate păstrează stabilitatea. Definiția și complexitatea sunt documentate în [NIST DADS — Merge Sort](https://xlinux.nist.gov/dads/HTML/mergesort.html).

Heap Sort construiește un max-heap în același vector, mută maximul la sfârșitul porțiunii active și reface proprietatea de heap. Nu necesită un vector auxiliar. Algoritmul și limita O(n log n) sunt descrise în [NIST DADS — Heapsort](https://xlinux.nist.gov/dads/HTML/heapSort.html).

Stabilitatea este o proprietate a codului, relevantă pentru extinderea de la chei numerice la înregistrări complete. Valorile egale din experiment nu poartă identități distincte, deci experimentul numeric nu măsoară stabilitatea.

## Metoda experimentală

1. Se creează un generator `std::mt19937` local cu seed 42. El este independent de generatorul jocurilor.
2. Pentru fiecare dimensiune n ∈ {250, 1000, 4000}, se generează întregi uniform în intervalul [−1 000 000, 1 000 000]. Sunt permise valori duplicate.
3. Din același vector se obțin trei distribuții: ordinea generată, ordinea crescătoare și ordinea descrescătoare.
4. Fiecare algoritm primește o copie identică a intrării. Generarea și copierea sunt excluse din timpul măsurat.
5. Se execută o încălzire necronometrată per algoritm și distribuție, apoi cinci repetări cronometrate. Ordinea algoritmilor se rotește între repetări.
6. Se măsoară timpul cu `std::chrono::steady_clock` și se raportează mediana în microsecunde. Alocarea bufferului intern pentru Merge Sort este inclusă în timp.
7. După fiecare sortare, în afara intervalului cronometrat, se compară întregul rezultat cu o referință produsă de `std::sort`. Orice diferență oprește experimentul cu eroare.
8. Numărul comparațiilor dintre chei se obține într-o execuție separată. În probele de timp, contorul este eliminat la compilare printr-un parametru de șablon.

`steady_clock` garantează că reperele de timp nu descresc și nu sunt ajustate precum ora calendaristică; vezi [proiectul standardului C++ — steady_clock](https://eel.is/c++draft/time.clock.steady). Nu sunt numărate comparațiile indicilor de buclă, mutările, alocările sau apelurile recursive.

Seed-ul reproduce datele și numărul comparațiilor în aceeași configurație de bibliotecă C++. Maparea realizată de `uniform_int_distribution` poate diferi între biblioteci standard; pentru comparații între platforme se recomandă exportarea și reutilizarea acelorași intrări. Timpii nu sunt determinist reproductibili.

## Rezultatele măsurate

Rularea inclusă în `experiments/benchmark_results.csv` a fost efectuată la 4 noiembrie 2026, pe macOS 26.6.2, arhitectură arm64, cu Apple clang 21.0.0. Compilare: `-std=c++17 -O2 -Wall -Wextra -Wpedantic`. Modelul exact al procesorului nu a fost disponibil în mediul de execuție. Sunt 27 de combinații algoritm–distribuție–dimensiune; fișierul conține valori măsurate, nu estimări.

Exemplu pentru n = 4000:

| Date | Algoritm | Mediană în µs | Comparații |
|---|---|---:|---:|
| Aleator | Insertion Sort | 2852,292 | 4 042 082 |
| Aleator | Merge Sort | 216,791 | 42 838 |
| Aleator | Heap Sort | 148,375 | 83 537 |
| Ordonat | Insertion Sort | 2,708 | 3 999 |
| Ordonat | Merge Sort | 105,708 | 23 728 |
| Ordonat | Heap Sort | 96,125 | 86 594 |
| Invers | Insertion Sort | 3245,083 | 7 998 000 |
| Invers | Merge Sort | 81,459 | 24 179 |
| Invers | Heap Sort | 74,958 | 80 151 |

Pe date aleatoare, creșterea n de la 1000 la 4000 multiplică numărul comparațiilor Insertion Sort de aproximativ 16,49 ori, față de aproximativ 4,91 ori pentru Merge Sort și 4,95 ori pentru Heap Sort. Pe date ordonate, Insertion Sort folosește exact n − 1 comparații și este cel mai rapid dintre cele trei în această rulare. Heap Sort este mai rapid decât Merge Sort pe datele aleatoare de dimensiune 4000, deși face mai multe comparații: costul total include și accesul la memorie, mutările și alocarea auxiliară.

Aceste observații sunt compatibile cu analiza asimptotică. Un experiment finit nu demonstrează o clasă de complexitate și nu stabilește un câștigător universal. Rezultatele la dimensiuni mici sunt sensibile la rezoluția cronometrării, optimizarea compilatorului, memoria cache și activitatea sistemului. Mediana a cinci probe reduce influența unor valori atipice, dar nu este un interval de încredere. Pentru raportul final se pot adăuga dimensiuni mai mari și mai multe repetări.

## Reproducere și verificare

Executabilul separat primește opțional calea fișierului CSV. La fiecare rulare, `run(42)` recalculează experimentul. Rezultatele livrate rămân un instantaneu al configurației de mai sus; o nouă rulare poate produce alți timpi.

```sh
clang++ -std=c++17 -O2 -Wall -Wextra -Wpedantic -Iinclude \
  src/benchmarks.cpp src/benchmark_main.cpp -o /tmp/casino_benchmark
/tmp/casino_benchmark experiments/benchmark_results.csv

clang++ -std=c++17 -O2 -Wall -Wextra -Wpedantic -Iinclude \
  src/benchmarks.cpp tests/test_benchmarks.cpp -o /tmp/test_benchmarks
/tmp/test_benchmarks
```

Testele compară 567 de rezultate de sortare cu referința standard: cazuri vide, un singur element, duplicate, numere negative, extreme int64 și intrări generate pentru dimensiuni de la 0 la 179. Verifică suplimentar numărul exact de comparații pentru Insertion Sort, repetabilitatea datelor și a contoarelor în două experimente complete, valori finite pentru timp și raportarea erorii la export într-o destinație inexistentă. Testele trebuie compilate fără `-DNDEBUG`, deoarece folosesc `assert`.
