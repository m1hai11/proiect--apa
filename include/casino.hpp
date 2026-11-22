#pragma once

#include <array>
#include <cstdint>
#include <list>
#include <memory>
#include <random>
#include <string>
#include <unordered_map>
#include <vector>

namespace casino {
// O unitate reprezintă o sutime de credit virtual. Nu se folosesc bani reali.
using Money = std::int64_t;
constexpr Money InitialBalance = 100000;
constexpr Money MaxWager = 100000000;

enum class RouletteBet { Red, Black, Even, Odd, Number };
struct Player {
    int id = 0;
    std::string name;
    Money balance = InitialBalance;
    std::uint64_t rounds = 0, wins = 0, losses = 0, pushes = 0;
    Money wagered = 0, paid = 0;
};
struct Round {
    std::uint64_t id = 0;
    int playerId = 0;
    std::string playerName, game, details, timestamp;
    Money wager = 0, payout = 0, balanceAfter = 0;
};
// Precondiție: ID-urile sunt strict crescătoare. Căutare binară explicită,
// O(log n) timp și O(1) spațiu auxiliar; nullptr dacă ID-ul nu există.
// Pointerul returnat rămâne valid numai până la modificarea vectorului.
const Round* binarySearchRounds(const std::vector<Round>& sortedHistory, std::uint64_t id);
struct Card {
    int rank = 1; // A=1, J=11, Q=12, K=13
    int suit = 0; // ♠, ♥, ♦, ♣
    std::string label() const;
};
struct BlackjackState {
    std::vector<Card> player, dealer;
    bool active = false, finished = false;
    Money wager = 0, payout = 0;
    std::string message;
};
int handValue(const std::vector<Card>& cards);
bool isRed(int number);
Money roulettePayout(Money wager, RouletteBet bet, int selectedNumber, int result);
Money slotsPayout(Money wager, const std::array<int, 3>& symbols);
const std::array<std::string, 5>& slotLabels();

class Casino {
public:
    explicit Casino(std::uint32_t seed = std::random_device{}());
    ~Casino();
    Casino(Casino&&) noexcept;
    Casino& operator=(Casino&&) noexcept;
    Casino(const Casino&) = delete;
    Casino& operator=(const Casino&) = delete;

    int addPlayer(const std::string& name);
    void selectPlayer(int id);
    const Player& currentPlayer() const;
    const std::vector<Player>& players() const { return players_; }
    const std::vector<Round>& history() const { return history_; }
    const Round* findRound(std::uint64_t id) const;
    const Round* findRoundBinary(std::uint64_t id) const;
    std::vector<Round> historyInOrder() const;
    std::vector<Player> leaderboard() const;
    const std::list<std::uint64_t>& recentRoundIds() const { return recent_; }

    Round playRoulette(Money wager, RouletteBet bet, int number = 0);
    Round playSlots(Money wager);
    void startBlackjack(Money wager);
    void hit();
    void stand();
    const BlackjackState& blackjack() const { return blackjack_; }
    bool blackjackActive() const { return blackjack_.active; }
    int lastRouletteNumber() const { return lastRoulette_; }
    const std::array<int, 3>& lastSlots() const { return lastSlots_; }

    void exportCSV(const std::string& path) const;
    void save(const std::string& path) const;
    void load(const std::string& path);

private:
    struct HistoryNode;
    std::unique_ptr<HistoryNode> historyRoot_;
    std::vector<Player> players_;
    std::unordered_map<int, std::size_t> playerIndex_;
    std::vector<Round> history_;
    std::list<std::uint64_t> recent_;
    std::mt19937 rng_;
    int currentId_ = 1;
    std::uint64_t nextRoundId_ = 1;
    BlackjackState blackjack_;
    std::vector<Card> deck_;
    int lastRoulette_ = -1;
    std::array<int, 3> lastSlots_{{-1, -1, -1}};

    Player& mutablePlayer();
    void requireIdle() const;
    void validateWager(Money wager) const;
    Round settle(Money wager, Money payout, const std::string& game,
                 const std::string& details, bool reserved = false);
    Card draw();
    void finishBlackjack(Money payout, const std::string& message);
    void rebuildIndexes();
    static int nodeHeight(const std::unique_ptr<HistoryNode>& node);
    static std::unique_ptr<HistoryNode> rotateLeft(std::unique_ptr<HistoryNode> node);
    static std::unique_ptr<HistoryNode> rotateRight(std::unique_ptr<HistoryNode> node);
    static std::unique_ptr<HistoryNode> insertHistory(
        std::unique_ptr<HistoryNode> node, std::uint64_t id, std::size_t index);
};
} // namespace casino
