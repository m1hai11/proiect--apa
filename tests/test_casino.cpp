#include "casino.hpp"

#include <algorithm>
#include <array>
#include <filesystem>
#include <fstream>
#include <functional>
#include <iomanip>
#include <iostream>
#include <limits>
#include <numeric>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string>

using namespace casino;
namespace {
int assertions = 0;
void check(bool condition, const std::string& message) {
    ++assertions;
    if (!condition) throw std::runtime_error(message);
}
template <class Function> void rejects(Function action, const std::string& message) {
    bool failed = false;
    try { action(); } catch (const std::exception&) { failed = true; }
    check(failed, message);
}
std::string readFile(const std::filesystem::path& p) {
    std::ifstream input(p, std::ios::binary);
    return {std::istreambuf_iterator<char>(input), std::istreambuf_iterator<char>()};
}
void writeFile(const std::filesystem::path& p, const std::string& contents) {
    std::ofstream out(p, std::ios::binary); out << contents;
}
std::string signedPayload(const std::string& payload) {
    std::uint64_t hash = 14695981039346656037ULL;
    for (unsigned char c : payload) { hash ^= c; hash *= 1099511628211ULL; }
    std::ostringstream out; out << "CASINO_LAB 1 " << std::hex << hash << '\n' << payload;
    return out.str();
}
void sameRound(const Round& a, const Round& b) {
    check(a.id == b.id && a.game == b.game && a.playerId == b.playerId && a.details == b.details &&
          a.wager == b.wager && a.payout == b.payout && a.balanceAfter == b.balanceAfter,
          "Resumed simulation must produce the same settlement");
}
void testBinarySearch() {
    const std::vector<Round> empty;
    check(binarySearchRounds(empty, 1) == nullptr, "Binary Search handles empty history");
    const auto maximum = std::numeric_limits<std::uint64_t>::max();
    std::vector<Round> singleton(1); singleton.front().id = maximum;
    check(binarySearchRounds(singleton, maximum) == &singleton.front(), "Binary Search finds singleton UINT64_MAX");
    check(binarySearchRounds(singleton, 0) == nullptr, "Binary Search singleton missing lower key");
    singleton.front().id = 1;
    check(binarySearchRounds(singleton, maximum) == nullptr, "Binary Search singleton missing upper key");

    std::vector<Round> sparse;
    for (auto id : {std::uint64_t(1), std::uint64_t(3), std::uint64_t(7), std::uint64_t(10),
                   std::uint64_t(31), maximum - 1, maximum}) {
        Round round; round.id = id; sparse.push_back(round);
    }
    for (const auto& round : sparse)
        check(binarySearchRounds(sparse, round.id) == &round, "Binary Search returns original first/middle/last sparse record");
    for (auto id : {std::uint64_t(0), std::uint64_t(2), std::uint64_t(4), std::uint64_t(6),
                   std::uint64_t(8), std::uint64_t(11), maximum - 2})
        check(binarySearchRounds(sparse, id) == nullptr, "Binary Search rejects gaps and lower boundary");

    // Independent linear oracle on many nonconsecutive IDs. Every stored key
    // and the gaps around it are checked, so arithmetic lookup cannot pass.
    std::vector<Round> large;
    std::uint64_t id = 10;
    for (std::size_t i = 0; i < 1024; ++i) {
        id += i % 7 + 1;
        Round round; round.id = id; round.details = "record " + std::to_string(i);
        large.push_back(std::move(round));
    }
    for (std::uint64_t query = 0; query <= large.back().id + 1; ++query) {
        const auto expected = std::find_if(large.begin(), large.end(),
            [query](const Round& round) { return round.id == query; });
        const Round* actual = binarySearchRounds(large, query);
        check(actual == (expected == large.end() ? nullptr : &*expected),
              "Binary Search matches independent linear reference on sparse history");
    }
    Casino fresh(42);
    check(fresh.findRoundBinary(1) == nullptr, "Casino Binary Search handles empty session");
}
void testRules() {
    for (auto kind : {RouletteBet::Red, RouletteBet::Black, RouletteBet::Even, RouletteBet::Odd}) {
        Money sum = 0;
        for (int n = 0; n <= 36; ++n) sum += roulettePayout(100, kind, 0, n);
        check(sum == 3600, "Outside roulette total return is 36/37");
        check(roulettePayout(100, kind, 0, 0) == 0, "Zero loses every outside bet");
    }
    for (int selected = 0; selected <= 36; ++selected) {
        for (int n = 0; n <= 36; ++n)
            check(roulettePayout(100, RouletteBet::Number, selected, n) == (selected == n ? 3600 : 0),
                  "Straight number only pays its selected pocket");
    }
    check(isRed(1) && isRed(36) && !isRed(2) && !isRed(0), "Roulette color boundaries");
    rejects([]{ roulettePayout(100, RouletteBet::Number, 37, 0); }, "Reject invalid pocket");
    rejects([]{ roulettePayout(100, static_cast<RouletteBet>(100), 0, 0); }, "Reject invalid bet enum");
    rejects([]{ roulettePayout(100, RouletteBet::Red, 0, 37); }, "Reject invalid outcome");
    Money total = 0; int triples = 0, pairs = 0, losses = 0;
    for (int a = 0; a < 5; ++a) for (int b = 0; b < 5; ++b) for (int c = 0; c < 5; ++c) {
        const Money payout = slotsPayout(100, {a,b,c}); total += payout;
        if (a == b && b == c) { ++triples; check(payout == (a == 4 ? 2000 : 1000), "Triple payout"); }
        else if (a == b || a == c || b == c) { ++pairs; check(payout == 100, "Exactly pair returns stake"); }
        else { ++losses; check(payout == 0, "Distinct symbols lose"); }
    }
    check(total == 12000 && triples == 5 && pairs == 60 && losses == 60, "125 slot states give RTP 96 percent");
    rejects([]{ slotsPayout(100, {-1,0,0}); }, "Reject invalid symbol");
    check(handValue({{1,0},{1,1},{9,2}}) == 21, "Multiple aces reduce correctly");
    check(handValue({{1,0},{6,1}}) == 17, "Soft 17");
    check(handValue({{1,0},{6,1},{10,2}}) == 17, "Soft hand becomes hard");
    check(handValue({{13,0},{12,1},{2,2}}) == 22, "Face card bust");
    check(handValue({{1,0},{13,1}}) == 21, "Natural blackjack");
    check(handValue({}) == 0, "Empty hand");
    rejects([]{ handValue({{0,0}}); }, "Reject invalid card");
}
void testProfilesAndAccounting() {
    Casino c(42);
    check(c.currentPlayer().balance == 100000, "Initial 1000 credits");
    const int id = c.addPlayer("Ana"); c.selectPlayer(id);
    check(c.currentPlayer().name == "Ana", "Switch local profile");
    rejects([&]{ c.addPlayer("Ana"); }, "Duplicate name");
    rejects([&]{ c.addPlayer("   "); }, "Blank name");
    rejects([&]{ c.addPlayer("A\nB"); }, "Control character name");
    rejects([&]{ c.selectPlayer(100); }, "Missing profile");
    for (Money wager : {Money(0), Money(-100), Money(50), Money(100001), MaxWager + 100}) {
        rejects([&]{ c.playSlots(wager); }, "Invalid wager");
        check(c.currentPlayer().balance == 100000 && c.history().empty(), "Invalid action leaves ledger intact");
    }
    Money balance = 100000, wagered = 0, paid = 0;
    for (int i = 0; i < 500; ++i) {
        const Round r = i % 2 == 0 ? c.playSlots(100) : c.playRoulette(100, RouletteBet::Red);
        balance = balance - r.wager + r.payout; wagered += r.wager; paid += r.payout;
        check(r.balanceAfter == balance && c.currentPlayer().balance == balance, "Ledger conservation");
        check(c.findRound(r.id) && c.findRound(r.id)->details == r.details, "AVL index finds every insertion");
        check(c.findRoundBinary(r.id) && c.findRoundBinary(r.id)->details == r.details,
              "Binary Search finds every append despite vector reallocations");
    }
    check(c.currentPlayer().rounds == 500 && c.currentPlayer().wagered == wagered && c.currentPlayer().paid == paid,
          "Aggregated statistics");
    check(c.currentPlayer().wins + c.currentPlayer().losses + c.currentPlayer().pushes == 500, "Outcome partition");
    for (std::uint64_t idToFind = 1; idToFind <= 500; ++idToFind) {
        check(c.findRound(idToFind)->id == idToFind, "AVL pointers remain valid after vector growth");
        check(c.findRoundBinary(idToFind) == c.findRound(idToFind), "Binary Search and AVL return the same stored record after growth");
    }
    check(c.findRound(0) == nullptr && c.findRound(9999) == nullptr, "Absent AVL key");
    check(c.findRoundBinary(0) == nullptr && c.findRoundBinary(9999) == nullptr, "Absent binary search key");
    const auto ordered = c.historyInOrder();
    check(ordered.size() == 500, "AVL inorder visits all records");
    for (std::size_t i = 0; i < ordered.size(); ++i)
        check(ordered[i].id == i + 1, "AVL inorder has ascending keys");
    check(c.recentRoundIds().size() == 20 && c.recentRoundIds().front() == 500 && c.recentRoundIds().back() == 481,
          "Recent linked list bounded and reverse chronological");
    const auto ranked = c.leaderboard();
    check(ranked.size() == 2 && ranked[0].paid - ranked[0].wagered >= ranked[1].paid - ranked[1].wagered,
          "Priority queue leaderboard by net profit");
    c.selectPlayer(1);
    check(c.currentPlayer().balance == 100000 && c.currentPlayer().rounds == 0, "Profiles isolated");
}
void testBlackjack() {
    bool naturalWin = false, bothNatural = false, dealerNatural = false;
    bool bust = false, soft17 = false, ordinaryWin = false, push = false;
    for (std::uint32_t seed = 0; seed < 3000; ++seed) {
        Casino c(seed); c.startBlackjack(100);
        if (!c.blackjackActive()) {
            const auto& b = c.blackjack();
            check(c.history().size() == 1 && b.finished, "Naturals settle at deal");
            if (handValue(b.player) == 21 && handValue(b.dealer) == 21) {
                bothNatural = true; check(c.currentPlayer().balance == 100000, "Double natural pushes");
            } else if (handValue(b.player) == 21) {
                naturalWin = true; check(c.currentPlayer().balance == 100150, "3:2 exact half-credit payout");
            } else {
                dealerNatural = true; check(c.currentPlayer().balance == 99900, "Dealer natural loses once");
            }
        } else {
            check(c.currentPlayer().balance == 99900 && c.history().empty(), "Active wager reserved, no completed round yet");
            rejects([&]{ c.playSlots(100); }, "Cannot play slots during blackjack");
            rejects([&]{ c.playRoulette(100, RouletteBet::Red); }, "Cannot play roulette during blackjack");
            rejects([&]{ c.startBlackjack(100); }, "Cannot reserve twice");
            rejects([&]{ c.selectPlayer(1); }, "Cannot switch profile during blackjack");
            rejects([&]{ c.addPlayer("Pending"); }, "Cannot create profile during blackjack");
            const bool wasSoft17 = c.blackjack().dealer.size() == 2 && handValue(c.blackjack().dealer) == 17 &&
                (c.blackjack().dealer[0].rank == 1 || c.blackjack().dealer[1].rank == 1);
            if (seed % 2 == 0) {
                c.stand();
                if (wasSoft17) { soft17 = true; check(c.blackjack().dealer.size() == 2, "Dealer stands on soft17"); }
            } else {
                while (c.blackjackActive()) c.hit();
                if (handValue(c.blackjack().player) > 21) {
                    bust = true; check(c.blackjack().payout == 0 && c.blackjack().dealer.size() == 2, "Player bust loses before dealer draws");
                }
            }
            if (c.blackjack().payout == 200) ordinaryWin = true;
            if (c.blackjack().payout == 100) push = true;
        }
        check(c.history().size() == 1 && c.currentPlayer().rounds == 1, "Exactly one settlement per hand");
        check(c.currentPlayer().balance == 100000 - 100 + c.blackjack().payout, "Reserved wager never charged twice");
        const auto before = c.currentPlayer().balance;
        rejects([&]{ c.hit(); }, "No hit after settlement"); rejects([&]{ c.stand(); }, "No stand after settlement");
        check(c.currentPlayer().balance == before, "Duplicate action cannot change credits");
        std::set<int> seen;
        for (const auto* group : {&c.blackjack().player, &c.blackjack().dealer}) for (const auto& card : *group)
            check(seen.insert(card.suit * 13 + card.rank).second, "Fisher-Yates deals no duplicate card");
        if (naturalWin && bothNatural && dealerNatural && bust && soft17 && ordinaryWin && push && seed > 100) break;
    }
    check(naturalWin && bothNatural && dealerNatural && bust && soft17 && ordinaryWin && push, "Blackjack branch coverage reached");
}
void testPersistence(const std::filesystem::path& directory) {
    const auto snapshot = directory / "state.dat";
    const auto corrupted = directory / "bad.dat";
    const auto csv = directory / "history.csv";
    Casino a(12345);
    for (int i = 0; i < 30; ++i) a.playRoulette(100, RouletteBet::Number, i);
    const int id = a.addPlayer("Mihai, \"Test\""); a.selectPlayer(id);
    a.playSlots(100);
    do { a.startBlackjack(100); } while (!a.blackjackActive());
    a.save(snapshot.string());
    Casino b(99); b.load(snapshot.string());
    check(b.currentPlayer().name == a.currentPlayer().name && b.currentPlayer().balance == a.currentPlayer().balance,
          "Profile and reserved balance restored");
    check(b.blackjackActive() && b.blackjack().player[0].label() == a.blackjack().player[0].label(), "Active hand restored");
    a.hit(); b.hit();
    if (a.blackjackActive()) { a.stand(); b.stand(); }
    sameRound(a.history().back(), b.history().back());
    for (int i = 0; i < 20; ++i) sameRound(a.playSlots(100), b.playSlots(100));
    check(b.findRound(1) && b.findRound(30), "AVL rebuilt after load");
    for (const auto& round : b.history())
        check(b.findRoundBinary(round.id) == &round, "Binary Search preserves every record across save/load and later appends");
    check(b.findRoundBinary(1)->playerId == 1 && b.findRoundBinary(31)->playerId == id,
          "Binary Search distinguishes records from different profiles");
    b.selectPlayer(1);
    check(b.findRoundBinary(31)->playerId == id, "Binary Search is global; profile visibility belongs to the UI");
    b.selectPlayer(id);
    a.save(snapshot.string()); b.load(snapshot.string());
    check(b.blackjack().finished && !b.blackjackActive(), "Finished hand restored");
    const auto before = b.currentPlayer().balance; const auto rounds = b.history().size();
    std::string invalid = readFile(snapshot); invalid.back() ^= 1; writeFile(corrupted, invalid);
    rejects([&]{ b.load(corrupted.string()); }, "Corruption checksum rejected");
    check(b.currentPlayer().balance == before && b.history().size() == rounds, "Failed load is transactional");
    // Re-sign inconsistent counters to verify ledger validation independently of checksum.
    std::string payload = readFile(snapshot); payload = payload.substr(payload.find('\n') + 1);
    const auto playerLine = payload.find('\n', payload.find("PLAYERS ")) + 1;
    const auto nameEnd = payload.find('"', payload.find('"', playerLine) + 1);
    const auto balanceEnd = payload.find(' ', nameEnd + 2);
    payload.replace(nameEnd + 2, balanceEnd - nameEnd - 2, "999999");
    writeFile(corrupted, signedPayload(payload));
    rejects([&]{ b.load(corrupted.string()); }, "Inconsistent ledger rejected even with valid checksum");
    check(b.currentPlayer().balance == before, "Validation failure leaves original balance intact");
    a.exportCSV(csv.string());
    const auto exported = readFile(csv);
    check(exported.find("\"Mihai, \"\"Test\"\"\"") != std::string::npos, "CSV quotes names safely");
    check(exported.find("Profit net") != std::string::npos, "CSV has unambiguous payouts");
    Casino formula(3); const int dangerous = formula.addPlayer("=1+1"); formula.selectPlayer(dangerous); formula.playSlots(100);
    formula.exportCSV(csv.string()); check(readFile(csv).find("\"'=1+1\"") != std::string::npos, "CSV formula strings escaped");
    Casino fresh(7); fresh.save(snapshot.string()); b.load(snapshot.string());
    check(b.history().empty() && b.currentPlayer().balance == InitialBalance, "Empty session roundtrip");
    check(b.historyInOrder().empty(), "Empty AVL traversal");
    check(b.findRoundBinary(1) == nullptr, "Binary Search sees empty history after replacing session on load");
    rejects([&]{ b.load((directory / "absent.dat").string()); }, "Missing save reports error");
}
void testInvalidSavedPayouts(const std::filesystem::path& directory) {
    const auto snapshot = directory / "payout-source.dat";
    const auto altered = directory / "payout-altered.dat";
    const auto unchanged = directory / "payout-unchanged.dat";
    Casino source(73);
    source.playRoulette(100, RouletteBet::Red);
    source.save(snapshot.string());
    std::string original = readFile(snapshot);
    original = original.substr(original.find('\n') + 1);

    // Each record is financially consistent and has a recomputed checksum.
    // Only the game's payout set is violated, so the old generic 36x bound
    // accepted all three fixtures. Their counters must not cause rejection.
    const std::array<std::pair<std::string, Money>, 3> invalid{{
        {"Ruletă", 100}, {"Sloturi", 200}, {"Blackjack", 1000}
    }};
    Casino target(79);
    const int profile = target.addPlayer("Profil păstrat");
    target.selectPlayer(profile);
    target.playSlots(200);
    target.save(unchanged.string());
    const auto expectedState = readFile(unchanged);

    auto replaceFirstRecord = [](std::string& payload, const std::string& tag,
                                 const std::string& record) {
        const auto first = payload.find('\n', payload.find(tag)) + 1;
        const auto last = payload.find('\n', first);
        payload.replace(first, last - first, record);
    };
    for (const auto& fixture : invalid) {
        auto round = source.history().front();
        round.game = fixture.first;
        round.payout = fixture.second;
        round.balanceAfter = InitialBalance - round.wager + round.payout;
        std::ostringstream player;
        player << round.playerId << ' ' << std::quoted(round.playerName) << ' '
               << round.balanceAfter << " 1 " << (round.payout > round.wager) << ' '
               << (round.payout < round.wager) << ' ' << (round.payout == round.wager)
               << ' ' << round.wager << ' ' << round.payout;
        std::ostringstream history;
        history << round.id << ' ' << round.playerId << ' ' << std::quoted(round.playerName)
                << ' ' << std::quoted(round.game) << ' ' << std::quoted(round.details)
                << ' ' << std::quoted(round.timestamp) << ' ' << round.wager
                << ' ' << round.payout << ' ' << round.balanceAfter;
        auto payload = original;
        replaceFirstRecord(payload, "PLAYERS ", player.str());
        replaceFirstRecord(payload, "HISTORY ", history.str());
        writeFile(altered, signedPayload(payload));
        bool rejectedByRules = false;
        try { target.load(altered.string()); }
        catch (const std::exception& error) {
            rejectedByRules = std::string(error.what()).find("Plată incompatibilă") != std::string::npos;
        }
        check(rejectedByRules, "Reject an impossible " + fixture.first + " payout despite a coherent ledger and checksum");
        target.save(unchanged.string());
        check(readFile(unchanged) == expectedState, "Rejected payout leaves full session and RNG unchanged");
    }
}
} // namespace

int main() {
    const auto directory = std::filesystem::temp_directory_path() /
        ("casino-engine-tests-" + std::to_string(std::random_device{}()));
    try {
        std::filesystem::create_directories(directory);
        testBinarySearch(); testRules(); testProfilesAndAccounting(); testBlackjack(); testPersistence(directory);
        testInvalidSavedPayouts(directory);
        std::filesystem::remove_all(directory);
        std::cout << "PASS: " << assertions << " assertions; Binary Search, rules, accounting, AVL, blackjack, save/load, CSV.\n";
        return 0;
    } catch (const std::exception& e) {
        std::filesystem::remove_all(directory);
        std::cerr << "FAIL after " << assertions << " assertions: " << e.what() << '\n';
        return 1;
    }
}
