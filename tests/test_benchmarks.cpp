#include "benchmarks.hpp"
#include <algorithm>
#include <cassert>
#include <cmath>
#include <iostream>
#include <limits>
#include <random>
#include <vector>

int main() {
    using namespace casino::bench;
    using Values = std::vector<std::int64_t>;
    const Algorithm algorithms[] = {Algorithm::Insertion, Algorithm::Merge, Algorithm::Heap};
    const std::vector<Values> cases = {
        {}, {9}, {2, 1}, {1, 2}, {2, 2, 2},
        {-7, 8, -7, 0, 100, -100},
        {std::numeric_limits<std::int64_t>::max(), 0,
         std::numeric_limits<std::int64_t>::min()},
        {9,8,7,6,5,4,3,2,1,0}, {0,1,2,3,4,5,6,7,8,9}
    };
    for (const auto& input : cases) {
        auto expected = input;
        std::sort(expected.begin(), expected.end());
        for (auto algorithm : algorithms) {
            auto actual = input;
            sort(actual, algorithm);
            assert(actual == expected);
        }
    }
    std::mt19937 rng(317);
    std::uniform_int_distribution<int> distribution(-20,20);
    for (std::size_t size = 0; size < 180; ++size) {
        Values input(size);
        for (auto& value : input) value = distribution(rng);
        auto expected = input;
        std::sort(expected.begin(), expected.end());
        for (auto algorithm : algorithms) {
            auto actual = input;
            sort(actual, algorithm);
            assert(actual == expected);
        }
    }
    Values sorted{1,2,3,4,5,6,7,8,9,10};
    assert(sort(sorted, Algorithm::Insertion) == 9);
    std::reverse(sorted.begin(), sorted.end());
    assert(sort(sorted, Algorithm::Insertion) == 45);
    const auto results = run(42);
    const auto repeat = run(42);
    assert(results.size() == 27 && repeat.size() == 27);
    for (std::size_t i = 0; i < results.size(); ++i) {
        assert(results[i].algorithm == repeat[i].algorithm);
        assert(results[i].distribution == repeat[i].distribution);
        assert(results[i].n == repeat[i].n);
        assert(results[i].comparisons == repeat[i].comparisons);
        assert(std::isfinite(results[i].medianMicroseconds));
        assert(results[i].medianMicroseconds >= 0);
    }
    bool rejected = false;
    try { exportCSV(results, "/no/such/directory/results.csv"); }
    catch (const std::runtime_error&) { rejected = true; }
    assert(rejected);
    std::cout << "Teste algoritmi: toate verificările au trecut (sortare, limite, repetabilitate, export).\n";
}
