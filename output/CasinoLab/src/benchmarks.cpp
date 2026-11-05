#include "benchmarks.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <fstream>
#include <iomanip>
#include <random>
#include <sstream>
#include <stdexcept>

namespace casino::bench {
namespace {
using Values = std::vector<std::int64_t>;

// Compilatorul elimină complet contorul din varianta cronometrată.
template<bool Count> struct Less {
    std::uint64_t comparisons = 0;
    bool operator()(std::int64_t left, std::int64_t right) {
        if constexpr (Count) ++comparisons;
        return left < right;
    }
};

template<class Compare>
void insertionSort(Values& values, Compare& less) {
    for (std::size_t i = 1; i < values.size(); ++i) {
        const auto key = values[i];
        std::size_t j = i;
        while (j > 0 && less(key, values[j - 1])) {
            values[j] = values[j - 1];
            --j;
        }
        values[j] = key;
    }
}

template<class Compare>
void mergeRange(Values& values, Values& buffer, std::size_t first,
                std::size_t last, Compare& less) {
    if (last - first < 2) return;
    const auto middle = first + (last - first) / 2;
    mergeRange(values, buffer, first, middle, less);
    mergeRange(values, buffer, middle, last, less);
    std::size_t left = first, right = middle, out = first;
    while (left < middle && right < last) {
        // La egalitate elementul din jumătatea stângă rămâne primul.
        buffer[out++] = less(values[right], values[left])
            ? values[right++] : values[left++];
    }
    while (left < middle) buffer[out++] = values[left++];
    while (right < last) buffer[out++] = values[right++];
    for (std::size_t i = first; i < last; ++i) values[i] = buffer[i];
}

template<class Compare>
void siftDown(Values& values, std::size_t root, std::size_t size, Compare& less) {
    while (root < size / 2) {
        std::size_t child = root * 2 + 1;
        if (child + 1 < size && less(values[child], values[child + 1])) ++child;
        if (!less(values[root], values[child])) return;
        std::swap(values[root], values[child]);
        root = child;
    }
}

template<class Compare>
void heapSort(Values& values, Compare& less) {
    for (std::size_t root = values.size() / 2; root > 0; --root)
        siftDown(values, root - 1, values.size(), less);
    for (std::size_t size = values.size(); size > 1; --size) {
        std::swap(values[0], values[size - 1]);
        siftDown(values, 0, size - 1, less);
    }
}

template<bool Count>
std::uint64_t execute(Values& values, Algorithm algorithm) {
    Less<Count> less;
    switch (algorithm) {
        case Algorithm::Insertion: insertionSort(values, less); break;
        case Algorithm::Merge: {
            Values buffer(values.size());
            mergeRange(values, buffer, 0, values.size(), less);
            break;
        }
        case Algorithm::Heap: heapSort(values, less); break;
        default: throw std::invalid_argument("Algoritm de sortare necunoscut.");
    }
    return less.comparisons;
}

void requireCorrect(const Values& values, const Values& expected) {
    if (values != expected)
        throw std::runtime_error("Experiment oprit: rezultatul sortării este incorect.");
}

std::string csvCell(const std::string& input) {
    std::string output = "\"";
    for (char c : input) { if (c == '"') output += '"'; output += c; }
    return output + '"';
}
} // namespace

std::uint64_t sort(Values& values, Algorithm algorithm) {
    return execute<true>(values, algorithm);
}

std::vector<Result> run(unsigned seed) {
    std::mt19937 random(seed); // Generator propriu: nu schimbă secvența jocurilor.
    std::uniform_int_distribution<std::int64_t> value(-1000000, 1000000);
    const std::array<std::size_t, 3> sizes{250, 1000, 4000};
    const std::array<std::string, 3> distributions{"aleator", "ordonat", "invers"};
    const std::array<Algorithm, 3> algorithms{
        Algorithm::Insertion, Algorithm::Merge, Algorithm::Heap};
    const std::array<std::string, 3> names{"Insertion Sort", "Merge Sort", "Heap Sort"};
    std::vector<Result> results;
    results.reserve(27);

    for (auto n : sizes) {
        Values randomInput(n);
        for (auto& element : randomInput) element = value(random);
        Values expected = randomInput;
        std::sort(expected.begin(), expected.end());
        for (const auto& distribution : distributions) {
            Values input = distribution == "aleator" ? randomInput : expected;
            if (distribution == "invers") std::reverse(input.begin(), input.end());

            // O încălzire per algoritm și set de date, exclusă din măsurători.
            for (auto algorithm : algorithms) {
                Values warmup = input;
                execute<false>(warmup, algorithm);
                requireCorrect(warmup, expected);
            }

            std::array<std::vector<double>, 3> timings;
            for (std::size_t repetition = 0; repetition < 5; ++repetition) {
                // Rotim ordinea execuției, pentru a reduce avantajul primului/ultimului.
                for (std::size_t position = 0; position < algorithms.size(); ++position) {
                    const auto i = (position + repetition) % algorithms.size();
                    Values working = input; // Copierea este în afara intervalului.
                    const auto start = std::chrono::steady_clock::now();
                    execute<false>(working, algorithms[i]);
                    const auto end = std::chrono::steady_clock::now();
                    requireCorrect(working, expected); // Verificarea nu este cronometrată.
                    timings[i].push_back(
                        std::chrono::duration<double, std::micro>(end - start).count());
                }
            }
            for (std::size_t i = 0; i < algorithms.size(); ++i) {
                std::sort(timings[i].begin(), timings[i].end());
                Values counted = input;
                const auto comparisons = execute<true>(counted, algorithms[i]);
                requireCorrect(counted, expected);
                results.push_back({names[i], distribution, n, timings[i][2], comparisons});
            }
        }
    }
    return results;
}

std::string describe(const std::vector<Result>& results) {
    std::ostringstream out;
    out << "Compararea a trei algoritmi de sortare\n"
        << "Aceleași date pentru fiecare algoritm; 5 repetări, timp median.\n"
        << "Timp în microsecunde. Comparațiile sunt numărate într-o rulare separată.\n\n"
        << std::left << std::setw(17) << "Algoritm" << std::setw(12) << "Date"
        << std::right << std::setw(7) << "n" << std::setw(15) << "Mediană µs"
        << std::setw(17) << "Comparații" << '\n';
    out << std::string(68, '-') << '\n';
    for (const auto& result : results) {
        out << std::left << std::setw(17) << result.algorithm
            << std::setw(12) << result.distribution << std::right << std::setw(7) << result.n
            << std::fixed << std::setprecision(3) << std::setw(15) << result.medianMicroseconds
            << std::setw(17) << result.comparisons << '\n';
    }
    out << "\nInsertion: O(n²) în cazul nefavorabil, O(n) pe date ordonate.\n"
        << "Merge și Heap: O(n log n) în cazul nefavorabil.\n"
        << "Timpii depind de calculator, compilare și sarcina sistemului.\n"
        << "Date sintetice: rezultatele financiare ale profilurilor nu sunt modificate.\n";
    return out.str();
}

void exportCSV(const std::vector<Result>& results, const std::string& path) {
    std::ofstream output(path);
    if (!output) throw std::runtime_error("Nu pot deschide fișierul pentru exportul experimentelor.");
    output << "algorithm,distribution,n,median_microseconds,comparisons\n";
    output << std::fixed << std::setprecision(6);
    for (const auto& result : results)
        output << csvCell(result.algorithm) << ',' << csvCell(result.distribution) << ','
               << result.n << ',' << result.medianMicroseconds << ',' << result.comparisons << '\n';
    output.close();
    if (!output) throw std::runtime_error("Exportul experimentelor nu a putut fi finalizat.");
}

} // namespace casino::bench
