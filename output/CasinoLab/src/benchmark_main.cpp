#include "benchmarks.hpp"
#include <iostream>
#include <stdexcept>

int main(int argc, char** argv) {
    try {
        if (argc > 2) throw std::invalid_argument("Utilizare: casino_benchmark [rezultate.csv]");
        const auto results = casino::bench::run(42);
        std::cout << "Seed: 42. Cinci repetări, o încălzire.\n\n"
                  << casino::bench::describe(results);
        if (argc == 2) {
            casino::bench::exportCSV(results, argv[1]);
            std::cout << "\nRezultate salvate în " << argv[1] << '\n';
        }
    } catch (const std::exception& error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
}
