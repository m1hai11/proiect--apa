#pragma once

#include <cstddef>
#include <cstdint>
#include <string>
#include <vector>

namespace casino::bench {

struct Result {
    std::string algorithm;
    std::string distribution;
    std::size_t n;
    double medianMicroseconds;
    std::uint64_t comparisons;
};

enum class Algorithm { Insertion, Merge, Heap };

// Sortare crescătoare; întoarce numărul comparațiilor dintre chei.
// Folosită în teste și pentru contorizare, separat de probele cronometrate.
std::uint64_t sort(std::vector<std::int64_t>& values, Algorithm algorithm);
std::vector<Result> run(unsigned seed = 42);
std::string describe(const std::vector<Result>& results);
void exportCSV(const std::vector<Result>& results, const std::string& path);

} // namespace casino::bench
