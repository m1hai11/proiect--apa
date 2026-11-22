CXX = clang++
CXXFLAGS = -std=c++17 -O2 -Wall -Wextra -Wpedantic -Iinclude
APP = CasinoLab.app

.PHONY: all app test benchmark clean
all: app

build:
	mkdir -p build

build/casino.o: src/casino.cpp include/casino.hpp | build
	$(CXX) $(CXXFLAGS) -c $< -o $@

build/benchmarks.o: src/benchmarks.cpp include/benchmarks.hpp | build
	$(CXX) $(CXXFLAGS) -c $< -o $@

$(APP)/Contents/MacOS/CasinoLab: src/main.mm src/RouletteWheel.mm src/RouletteWheel.h src/CardSlotViews.mm src/CardSlotViews.h src/CasinoStyle.h src/CasinoStyle.mm src/RouletteBettingBoard.h src/RouletteBettingBoard.mm src/CasinoSlotLever.h src/CasinoSlotLever.mm build/casino.o build/benchmarks.o resources/Info.plist
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	$(CXX) $(CXXFLAGS) -fobjc-arc -framework Cocoa -framework QuartzCore src/main.mm src/RouletteWheel.mm src/CardSlotViews.mm src/CasinoStyle.mm src/RouletteBettingBoard.mm src/CasinoSlotLever.mm build/casino.o build/benchmarks.o -o build/CasinoLab.next
	mv build/CasinoLab.next $@
	cp resources/Info.plist $(APP)/Contents/Info.plist

app: $(APP)/Contents/MacOS/CasinoLab

build/test_casino: tests/test_casino.cpp build/casino.o | build
	$(CXX) $(CXXFLAGS) $^ -o $@

build/test_benchmarks: tests/test_benchmarks.cpp build/benchmarks.o | build
	$(CXX) $(CXXFLAGS) $^ -o $@

test: build/test_casino build/test_benchmarks
	./build/test_casino
	./build/test_benchmarks

build/benchmark: src/benchmark_main.cpp build/benchmarks.o | build
	$(CXX) $(CXXFLAGS) $^ -o $@

benchmark: build/benchmark
	mkdir -p experiments
	./build/benchmark experiments/benchmark_results.csv

clean:
	rm -rf build CasinoLab.app
