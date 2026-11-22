#include "casino.hpp"

#include <algorithm>
#include <chrono>
#include <ctime>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <limits>
#include <locale>
#include <numeric>
#include <queue>
#include <set>
#include <sstream>
#include <stdexcept>
#include <utility>

namespace casino {
namespace {
constexpr Money MaxTotal = 1000000000000000LL;
constexpr std::size_t MaxRounds = 100000;
constexpr std::size_t MaxPlayers = 10000;

void require(bool condition, const std::string& message) {
    if (!condition) throw std::runtime_error(message);
}
void validBaseWager(Money wager) {
    require(wager > 0 && wager % 100 == 0 && wager <= MaxWager,
            "Miza trebuie să fie un număr întreg de credite, între 1 și 1 000 000.");
}
Money addMoney(Money a, Money b) {
    require(a >= 0 && b >= 0 && a <= MaxTotal - b,
            "Limita de credite a simulării a fost atinsă.");
    return a + b;
}
std::string nowUTC() {
    const auto t = std::time(nullptr);
    std::ostringstream out;
    out << std::put_time(std::gmtime(&t), "%Y-%m-%dT%H:%M:%SZ");
    return out.str();
}
std::string cardsText(const std::vector<Card>& cards) {
    std::string out;
    for (const auto& card : cards) {
        if (!out.empty()) out += " ";
        out += card.label();
    }
    return out;
}
std::string csvField(const std::string& text) {
    std::string out = "\"";
    // Prevent spreadsheet formula execution when an exported name starts with a formula marker.
    if (!text.empty() && (text[0] == '=' || text[0] == '+' || text[0] == '-' || text[0] == '@')) out += "'";
    for (char c : text) { if (c == '"') out += '"'; out += c; }
    return out + '"';
}
std::string moneyText(Money amount) {
    std::ostringstream out;
    out.imbue(std::locale::classic());
    out << amount / 100 << '.' << std::setw(2) << std::setfill('0') << amount % 100;
    return out.str();
}
std::uint64_t checksum(const std::string& bytes) {
    std::uint64_t hash = 14695981039346656037ULL;
    for (unsigned char byte : bytes) { hash ^= byte; hash *= 1099511628211ULL; }
    return hash;
}
void atomicWrite(const std::string& path, const std::string& contents) {
    require(!path.empty(), "Calea fișierului este goală.");
    const std::filesystem::path target(path);
    auto temp = target;
    temp += ".tmp." + std::to_string(std::random_device{}());
    try {
        std::ofstream file(temp, std::ios::binary | std::ios::trunc);
        require(bool(file), "Fișierul nu poate fi creat: " + path);
        file.write(contents.data(), static_cast<std::streamsize>(contents.size()));
        file.flush();
        require(bool(file), "Scrierea fișierului a eșuat: " + path);
        file.close();
        require(!file.fail(), "Închiderea fișierului a eșuat: " + path);
        std::filesystem::rename(temp, target);
    } catch (...) {
        std::error_code error;
        std::filesystem::remove(temp, error);
        throw;
    }
}
bool validName(const std::string& name) {
    if (name.empty() || name.size() > 80) return false;
    bool visible = false;
    for (unsigned char c : name) {
        if (c < 32 || c == 127) return false;
        if (c != ' ') visible = true;
    }
    return visible;
}
void expectTag(std::istream& input, const std::string& tag) {
    std::string actual;
    require(bool(input >> actual) && actual == tag, "Structura salvării este invalidă: " + tag);
}
void writeCards(std::ostream& out, const std::string& tag, const std::vector<Card>& cards) {
    out << tag << ' ' << cards.size();
    for (const auto& c : cards) out << ' ' << c.rank << ' ' << c.suit;
    out << '\n';
}
std::vector<Card> readCards(std::istream& input, const std::string& tag) {
    expectTag(input, tag);
    std::size_t count = 0;
    require(bool(input >> count) && count <= 52, "Pachet invalid în salvare.");
    std::vector<Card> cards(count);
    for (auto& c : cards) {
        require(bool(input >> c.rank >> c.suit) && c.rank >= 1 && c.rank <= 13 && c.suit >= 0 && c.suit <= 3,
                "Carte invalidă în salvare.");
    }
    return cards;
}
} // namespace

std::string Card::label() const {
    static const std::array<std::string, 13> ranks{{"A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"}};
    static const std::array<std::string, 4> suits{{"♠", "♥", "♦", "♣"}};
    require(rank >= 1 && rank <= 13 && suit >= 0 && suit <= 3, "Carte invalidă.");
    return ranks[static_cast<std::size_t>(rank - 1)] + suits[static_cast<std::size_t>(suit)];
}
int handValue(const std::vector<Card>& cards) {
    int total = 0, aces = 0;
    for (const auto& c : cards) {
        require(c.rank >= 1 && c.rank <= 13 && c.suit >= 0 && c.suit <= 3, "Carte invalidă.");
        if (c.rank == 1) { total += 11; ++aces; }
        else total += std::min(c.rank, 10);
    }
    while (total > 21 && aces > 0) { total -= 10; --aces; }
    return total;
}
bool isRed(int number) {
    static const std::array<int, 18> red{{1,3,5,7,9,12,14,16,18,19,21,23,25,27,30,32,34,36}};
    return std::find(red.begin(), red.end(), number) != red.end();
}
Money roulettePayout(Money wager, RouletteBet bet, int selectedNumber, int result) {
    validBaseWager(wager);
    require(result >= 0 && result <= 36, "Rezultat de ruletă invalid.");
    switch (bet) {
        case RouletteBet::Number:
            require(selectedNumber >= 0 && selectedNumber <= 36, "Alege un număr între 0 și 36.");
            return result == selectedNumber ? wager * 36 : 0;
        case RouletteBet::Red: return result != 0 && isRed(result) ? wager * 2 : 0;
        case RouletteBet::Black: return result != 0 && !isRed(result) ? wager * 2 : 0;
        case RouletteBet::Even: return result != 0 && result % 2 == 0 ? wager * 2 : 0;
        case RouletteBet::Odd: return result != 0 && result % 2 == 1 ? wager * 2 : 0;
    }
    throw std::runtime_error("Tip de pariu invalid.");
}
const std::array<std::string, 5>& slotLabels() {
    static const std::array<std::string, 5> labels{{"Cireșe", "Lămâie", "Clopot", "Stea", "7"}};
    return labels;
}
Money slotsPayout(Money wager, const std::array<int, 3>& symbols) {
    validBaseWager(wager);
    for (int s : symbols) require(s >= 0 && s < 5, "Simbol de slot invalid.");
    if (symbols[0] == symbols[1] && symbols[1] == symbols[2]) return wager * (symbols[0] == 4 ? 20 : 10);
    if (symbols[0] == symbols[1] || symbols[0] == symbols[2] || symbols[1] == symbols[2]) return wager;
    return 0;
}

struct Casino::HistoryNode {
    std::uint64_t id;
    std::size_t index;
    int height = 1;
    std::unique_ptr<HistoryNode> left, right;
    HistoryNode(std::uint64_t key, std::size_t value) : id(key), index(value) {}
};
int Casino::nodeHeight(const std::unique_ptr<HistoryNode>& node) { return node ? node->height : 0; }
std::unique_ptr<Casino::HistoryNode> Casino::rotateLeft(std::unique_ptr<HistoryNode> node) {
    auto root = std::move(node->right);
    node->right = std::move(root->left);
    node->height = 1 + std::max(nodeHeight(node->left), nodeHeight(node->right));
    root->left = std::move(node);
    root->height = 1 + std::max(nodeHeight(root->left), nodeHeight(root->right));
    return root;
}
std::unique_ptr<Casino::HistoryNode> Casino::rotateRight(std::unique_ptr<HistoryNode> node) {
    auto root = std::move(node->left);
    node->left = std::move(root->right);
    node->height = 1 + std::max(nodeHeight(node->left), nodeHeight(node->right));
    root->right = std::move(node);
    root->height = 1 + std::max(nodeHeight(root->left), nodeHeight(root->right));
    return root;
}
std::unique_ptr<Casino::HistoryNode> Casino::insertHistory(std::unique_ptr<HistoryNode> node,
                                                         std::uint64_t id, std::size_t index) {
    if (!node) return std::make_unique<HistoryNode>(id, index);
    if (id < node->id) node->left = insertHistory(std::move(node->left), id, index);
    else if (id > node->id) node->right = insertHistory(std::move(node->right), id, index);
    else throw std::runtime_error("Identificator de rundă duplicat.");
    node->height = 1 + std::max(nodeHeight(node->left), nodeHeight(node->right));
    const int balance = nodeHeight(node->left) - nodeHeight(node->right);
    if (balance > 1) {
        if (id > node->left->id) node->left = rotateLeft(std::move(node->left));
        return rotateRight(std::move(node));
    }
    if (balance < -1) {
        if (id < node->right->id) node->right = rotateRight(std::move(node->right));
        return rotateLeft(std::move(node));
    }
    return node;
}
Casino::Casino(std::uint32_t seed) : rng_(seed) { addPlayer("Jucător 1"); }
Casino::~Casino() = default;
Casino::Casino(Casino&&) noexcept = default;
Casino& Casino::operator=(Casino&&) noexcept = default;
void Casino::requireIdle() const { require(!blackjack_.active, "Termină mâna de blackjack înainte de această acțiune."); }
int Casino::addPlayer(const std::string& name) {
    requireIdle();
    require(validName(name), "Numele trebuie să conțină între 1 și 80 de octeți, fără caractere de control.");
    require(players_.size() < MaxPlayers, "Limita de profiluri a fost atinsă.");
    for (const auto& p : players_) require(p.name != name, "Există deja un profil cu acest nume.");
    const int id = static_cast<int>(players_.size()) + 1;
    Player player; player.id = id; player.name = name;
    players_.push_back(std::move(player));
    playerIndex_[id] = players_.size() - 1;
    return id;
}
void Casino::selectPlayer(int id) {
    requireIdle();
    require(playerIndex_.count(id) != 0, "Profil inexistent.");
    currentId_ = id;
}
const Player& Casino::currentPlayer() const { return players_.at(playerIndex_.at(currentId_)); }
Player& Casino::mutablePlayer() { return players_.at(playerIndex_.at(currentId_)); }
void Casino::validateWager(Money wager) const {
    validBaseWager(wager);
    require(wager <= currentPlayer().balance, "Sold insuficient pentru această miză.");
    require(history_.size() < MaxRounds, "Limita de 100 000 de runde a fost atinsă.");
    require(currentPlayer().paid <= MaxTotal - wager * 36 && currentPlayer().wagered <= MaxTotal - wager,
            "Limita statisticilor a fost atinsă.");
    require(currentPlayer().balance <= MaxTotal - wager * 36, "Limita soldului a fost atinsă.");
}
Round Casino::settle(Money wager, Money payout, const std::string& game,
                     const std::string& details, bool reserved) {
    auto& p = mutablePlayer();
    const Money balance = addMoney(p.balance - (reserved ? 0 : wager), payout);
    Round round;
    round.id = nextRoundId_; round.playerId = p.id; round.playerName = p.name;
    round.game = game; round.details = details; round.timestamp = nowUTC();
    round.wager = wager; round.payout = payout; round.balanceAfter = balance;
    // ID-ul următor este monoton; adăugarea la final păstrează vectorul
    // strict ordonat, precondiția pentru Binary Search, fără resortare.
    history_.push_back(round);
    historyRoot_ = insertHistory(std::move(historyRoot_), round.id, history_.size() - 1);
    recent_.push_front(round.id);
    if (recent_.size() > 20) recent_.pop_back();
    p.balance = balance;
    p.wagered = addMoney(p.wagered, wager); p.paid = addMoney(p.paid, payout);
    ++p.rounds;
    if (payout > wager) ++p.wins; else if (payout < wager) ++p.losses; else ++p.pushes;
    ++nextRoundId_;
    return round;
}
Round Casino::playRoulette(Money wager, RouletteBet bet, int number) {
    requireIdle(); validateWager(wager);
    // Validate the selection before consuming random state or charging the account.
    roulettePayout(wager, bet, number, 0);
    lastRoulette_ = std::uniform_int_distribution<int>(0, 36)(rng_);
    static const std::array<std::string, 5> names{{"roșu", "negru", "par", "impar", "număr"}};
    std::string selected = names[static_cast<std::size_t>(bet)];
    if (bet == RouletteBet::Number) selected += " " + std::to_string(number);
    const std::string color = lastRoulette_ == 0 ? "verde" : (isRed(lastRoulette_) ? "roșu" : "negru");
    return settle(wager, roulettePayout(wager, bet, number, lastRoulette_), "Ruletă",
                  "Pariu: " + selected + "; rezultat: " + std::to_string(lastRoulette_) + " (" + color + ")");
}
Round Casino::playSlots(Money wager) {
    requireIdle(); validateWager(wager);
    // Extrageri independente CU înlocuire: triplele rămân posibile.
    for (int& symbol : lastSlots_) symbol = std::uniform_int_distribution<int>(0, 4)(rng_);
    std::string detail;
    for (int symbol : lastSlots_) { if (!detail.empty()) detail += " | "; detail += slotLabels()[symbol]; }
    return settle(wager, slotsPayout(wager, lastSlots_), "Sloturi", detail);
}
Card Casino::draw() {
    require(!deck_.empty(), "Pachetul de cărți este gol.");
    Card card = deck_.back(); deck_.pop_back(); return card;
}
void Casino::startBlackjack(Money wager) {
    requireIdle(); validateWager(wager);
    deck_.clear();
    for (int suit = 0; suit < 4; ++suit) for (int rank = 1; rank <= 13; ++rank) deck_.push_back({rank,suit});
    // Fisher–Yates: schimbăm poziția i cu o poziție uniformă din [0,i].
    for (std::size_t i = deck_.size() - 1; i > 0; --i) {
        const auto j = std::uniform_int_distribution<std::size_t>(0, i)(rng_);
        std::swap(deck_[i], deck_[j]);
    }
    blackjack_ = BlackjackState{};
    blackjack_.wager = wager; blackjack_.active = true;
    blackjack_.message = "Alege Carte sau Stai. Dealerul se oprește la 17, inclusiv soft 17.";
    mutablePlayer().balance -= wager; // Miza se rezervă o singură dată.
    blackjack_.player.push_back(draw()); blackjack_.dealer.push_back(draw());
    blackjack_.player.push_back(draw()); blackjack_.dealer.push_back(draw());
    const bool playerNatural = handValue(blackjack_.player) == 21;
    const bool dealerNatural = handValue(blackjack_.dealer) == 21;
    if (playerNatural && dealerNatural) finishBlackjack(wager, "Ambele mâini au blackjack. Egalitate.");
    else if (dealerNatural) finishBlackjack(0, "Dealerul are blackjack.");
    else if (playerNatural) finishBlackjack(wager * 5 / 2, "Blackjack! Câștig net 3:2.");
}
void Casino::finishBlackjack(Money payout, const std::string& message) {
    require(blackjack_.active, "Nu există o mână activă.");
    const std::string detail = message + " Jucător: " + cardsText(blackjack_.player) +
        " (" + std::to_string(handValue(blackjack_.player)) + "); dealer: " + cardsText(blackjack_.dealer) +
        " (" + std::to_string(handValue(blackjack_.dealer)) + ").";
    settle(blackjack_.wager, payout, "Blackjack", detail, true);
    blackjack_.payout = payout; blackjack_.message = message;
    blackjack_.active = false; blackjack_.finished = true;
}
void Casino::hit() {
    require(blackjack_.active, "Începe o mână de blackjack.");
    blackjack_.player.push_back(draw());
    const int value = handValue(blackjack_.player);
    if (value > 21) finishBlackjack(0, "Ai depășit 21.");
    else if (value == 21) stand();
}
void Casino::stand() {
    require(blackjack_.active, "Începe o mână de blackjack.");
    while (handValue(blackjack_.dealer) < 17) blackjack_.dealer.push_back(draw());
    const int player = handValue(blackjack_.player), dealer = handValue(blackjack_.dealer);
    if (dealer > 21) finishBlackjack(blackjack_.wager * 2, "Dealerul a depășit 21. Ai câștigat.");
    else if (player > dealer) finishBlackjack(blackjack_.wager * 2, "Ai câștigat mâna.");
    else if (player == dealer) finishBlackjack(blackjack_.wager, "Egalitate. Miza se restituie.");
    else finishBlackjack(0, "Dealerul a câștigat mâna.");
}
const Round* binarySearchRounds(const std::vector<Round>& sortedHistory, std::uint64_t id) {
    // Intervalul rămas de cercetat este [left, right). Nu scădem 1 din zero,
    // iar formula mijlocului evită adunarea a doi indici potențial mari.
    std::size_t left = 0, right = sortedHistory.size();
    while (left < right) {
        const std::size_t middle = left + (right - left) / 2;
        const Round& round = sortedHistory[middle];
        if (round.id == id) return &round;
        if (round.id < id) left = middle + 1;
        else right = middle;
    }
    return nullptr;
}
const Round* Casino::findRoundBinary(std::uint64_t id) const {
    return binarySearchRounds(history_, id);
}
const Round* Casino::findRound(std::uint64_t id) const {
    const auto* node = historyRoot_.get();
    while (node) {
        if (id == node->id) return &history_[node->index];
        node = id < node->id ? node->left.get() : node->right.get();
    }
    return nullptr;
}
std::vector<Round> Casino::historyInOrder() const {
    // Parcurgere inordine explicită: stânga, nod, dreapta. O(n) timp.
    std::vector<Round> result;
    result.reserve(history_.size());
    std::vector<const HistoryNode*> stack;
    const auto* node = historyRoot_.get();
    while (node || !stack.empty()) {
        while (node) { stack.push_back(node); node = node->left.get(); }
        node = stack.back(); stack.pop_back();
        result.push_back(history_[node->index]);
        node = node->right.get();
    }
    return result;
}
std::vector<Player> Casino::leaderboard() const {
    // Coada cu priorități ordonează după profit net; egalitățile după ID.
    auto lowerPriority = [](const Player& a, const Player& b) {
        const Money profitA = a.paid - a.wagered, profitB = b.paid - b.wagered;
        return profitA == profitB ? a.id > b.id : profitA < profitB;
    };
    std::priority_queue<Player, std::vector<Player>, decltype(lowerPriority)> queue(lowerPriority, players_);
    std::vector<Player> result; result.reserve(players_.size());
    while (!queue.empty()) { result.push_back(queue.top()); queue.pop(); }
    return result;
}
void Casino::rebuildIndexes() {
    historyRoot_.reset(); playerIndex_.clear(); recent_.clear();
    for (std::size_t i = 0; i < players_.size(); ++i) playerIndex_[players_[i].id] = i;
    for (std::size_t i = 0; i < history_.size(); ++i) {
        historyRoot_ = insertHistory(std::move(historyRoot_), history_[i].id, i);
        recent_.push_front(history_[i].id);
        if (recent_.size() > 20) recent_.pop_back();
    }
}
void Casino::exportCSV(const std::string& path) const {
    std::ostringstream out;
    out << "ID,Data UTC,ID profil,Profil,Joc,Miza,Plata totala,Profit net,Sold dupa,Detalii\n";
    for (const auto& r : history_) {
        out << r.id << ',' << csvField(r.timestamp) << ',' << r.playerId << ',' << csvField(r.playerName)
            << ',' << csvField(r.game) << ',' << moneyText(r.wager) << ',' << moneyText(r.payout) << ',';
        const Money profit = r.payout - r.wager;
        if (profit < 0) out << '-';
        out << moneyText(profit < 0 ? -profit : profit) << ',' << moneyText(r.balanceAfter) << ','
            << csvField(r.details) << '\n';
    }
    atomicWrite(path, out.str());
}
void Casino::save(const std::string& path) const {
    std::ostringstream data;
    data.imbue(std::locale::classic());
    data << "CURRENT " << currentId_ << ' ' << nextRoundId_ << '\n';
    data << "RNG " << rng_ << '\n';
    data << "PLAYERS " << players_.size() << '\n';
    for (const auto& p : players_) data << p.id << ' ' << std::quoted(p.name) << ' ' << p.balance << ' '
        << p.rounds << ' ' << p.wins << ' ' << p.losses << ' ' << p.pushes << ' ' << p.wagered << ' ' << p.paid << '\n';
    data << "HISTORY " << history_.size() << '\n';
    for (const auto& r : history_) data << r.id << ' ' << r.playerId << ' ' << std::quoted(r.playerName) << ' '
        << std::quoted(r.game) << ' ' << std::quoted(r.details) << ' ' << std::quoted(r.timestamp) << ' '
        << r.wager << ' ' << r.payout << ' ' << r.balanceAfter << '\n';
    data << "BLACKJACK " << blackjack_.active << ' ' << blackjack_.finished << ' ' << blackjack_.wager << ' '
        << blackjack_.payout << ' ' << std::quoted(blackjack_.message) << '\n';
    writeCards(data, "PLAYER_HAND", blackjack_.player);
    writeCards(data, "DEALER_HAND", blackjack_.dealer);
    writeCards(data, "DECK", deck_);
    data << "LAST " << lastRoulette_;
    for (int s : lastSlots_) data << ' ' << s;
    data << "\nEND\n";
    const auto payload = data.str();
    std::ostringstream file;
    file << "CASINO_LAB 1 " << std::hex << checksum(payload) << '\n' << payload;
    atomicWrite(path, file.str());
}
void Casino::load(const std::string& path) {
    std::ifstream file(path, std::ios::binary | std::ios::ate);
    require(bool(file), "Salvarea nu poate fi deschisă: " + path);
    const auto length = file.tellg();
    require(length >= 0 && length <= 64 * 1024 * 1024, "Dimensiune invalidă a salvării.");
    file.seekg(0);
    std::string header;
    require(bool(std::getline(file, header)), "Salvare goală.");
    std::istringstream signature(header);
    std::string magic; int version = 0; std::uint64_t expected = 0;
    require(bool(signature >> magic >> version >> std::hex >> expected) && magic == "CASINO_LAB" && version == 1,
            "Format sau versiune de salvare necunoscută.");
    signature >> std::ws;
    require(signature.eof(), "Antet de salvare invalid.");
    const std::string payload((std::istreambuf_iterator<char>(file)), std::istreambuf_iterator<char>());
    require(checksum(payload) == expected, "Salvarea este deteriorată (sumă de control invalidă).");
    std::istringstream data(payload); data.imbue(std::locale::classic());
    Casino candidate(0);
    candidate.players_.clear(); candidate.history_.clear();
    expectTag(data, "CURRENT");
    require(bool(data >> candidate.currentId_ >> candidate.nextRoundId_), "Stare curentă invalidă.");
    expectTag(data, "RNG"); require(bool(data >> candidate.rng_), "Generator aleator invalid.");
    expectTag(data, "PLAYERS");
    std::size_t count = 0;
    require(bool(data >> count) && count > 0 && count <= MaxPlayers, "Număr de profiluri invalid.");
    candidate.players_.resize(count);
    std::set<std::string> names;
    for (std::size_t i = 0; i < count; ++i) {
        auto& p = candidate.players_[i];
        require(bool(data >> p.id >> std::quoted(p.name) >> p.balance >> p.rounds >> p.wins >> p.losses >> p.pushes >> p.wagered >> p.paid),
                "Profil incomplet în salvare.");
        require(p.id == static_cast<int>(i) + 1 && validName(p.name) && names.insert(p.name).second,
                "Identitate de profil invalidă.");
        require(p.balance >= 0 && p.balance <= MaxTotal && p.wagered >= 0 && p.wagered <= MaxTotal && p.paid >= 0 && p.paid <= MaxTotal,
                "Valori financiare invalide în profil.");
    }
    require(candidate.currentId_ >= 1 && candidate.currentId_ <= static_cast<int>(count), "Profil curent invalid.");
    expectTag(data, "HISTORY");
    require(bool(data >> count) && count <= MaxRounds, "Număr de runde invalid.");
    candidate.history_.resize(count);
    std::vector<Player> calculated = candidate.players_;
    for (auto& p : calculated) { p.balance = InitialBalance; p.rounds = p.wins = p.losses = p.pushes = 0; p.wagered = p.paid = 0; }
    for (std::size_t i = 0; i < count; ++i) {
        auto& r = candidate.history_[i];
        require(bool(data >> r.id >> r.playerId >> std::quoted(r.playerName) >> std::quoted(r.game) >> std::quoted(r.details)
                         >> std::quoted(r.timestamp) >> r.wager >> r.payout >> r.balanceAfter), "Rundă incompletă în salvare.");
        // Verificarea secvenței păstrează și ordinea strict crescătoare
        // necesară căutării binare după încărcarea unei sesiuni.
        require(r.id == i + 1 && r.playerId >= 1 && r.playerId <= static_cast<int>(calculated.size()), "Identificator de rundă invalid.");
        auto& p = calculated[static_cast<std::size_t>(r.playerId - 1)];
        require(r.playerName == p.name && (r.game == "Ruletă" || r.game == "Sloturi" || r.game == "Blackjack") &&
                r.details.size() <= 4096 && r.timestamp.size() == 20, "Date descriptive invalide în istoric.");
        validBaseWager(r.wager);
        require(r.wager <= p.balance, "Miză fără acoperire în istoric.");
        // Un bilanț coerent nu este suficient: plata trebuie să aparțină
        // mulțimii de plăți permise de joc. Miza a fost deja limitată mai sus,
        // astfel încât toate multiplicările de mai jos sunt sigure.
        const bool validPayout = r.game == "Ruletă"
            ? (r.payout == 0 || r.payout == r.wager * 2 || r.payout == r.wager * 36)
            : r.game == "Sloturi"
                ? (r.payout == 0 || r.payout == r.wager || r.payout == r.wager * 10 || r.payout == r.wager * 20)
                : (r.payout == 0 || r.payout == r.wager || r.payout == r.wager * 2 || r.payout == r.wager * 5 / 2);
        require(validPayout, "Plată incompatibilă cu regulile jocului în istoric.");
        p.balance = addMoney(p.balance - r.wager, r.payout);
        require(p.balance == r.balanceAfter, "Sold inconsistent în istoric.");
        p.wagered = addMoney(p.wagered, r.wager); p.paid = addMoney(p.paid, r.payout); ++p.rounds;
        if (r.payout > r.wager) ++p.wins; else if (r.payout < r.wager) ++p.losses; else ++p.pushes;
    }
    require(candidate.nextRoundId_ == count + 1, "Secvență de runde invalidă.");
    expectTag(data, "BLACKJACK");
    auto& b = candidate.blackjack_;
    int active = 0, finished = 0;
    require(bool(data >> active >> finished >> b.wager >> b.payout >> std::quoted(b.message)) &&
            (active == 0 || active == 1) && (finished == 0 || finished == 1) && !(active && finished) && b.message.size() <= 4096,
            "Stare blackjack invalidă.");
    b.active = active != 0; b.finished = finished != 0;
    b.player = readCards(data, "PLAYER_HAND"); b.dealer = readCards(data, "DEALER_HAND");
    candidate.deck_ = readCards(data, "DECK");
    if (b.active || b.finished) {
        validBaseWager(b.wager);
        require(b.player.size() >= 2 && b.dealer.size() >= 2 && b.payout >= 0 && b.payout <= b.wager * 5 / 2,
                "Mână blackjack invalidă.");
        std::set<int> cards;
        for (const auto* group : {&b.player, &b.dealer, &candidate.deck_}) for (const auto& c : *group)
            require(cards.insert(c.suit * 13 + c.rank).second, "Carte duplicată în salvare.");
        require(cards.size() == 52, "Pachet incomplet în salvare.");
        if (b.active) {
            require(b.payout == 0 && b.dealer.size() == 2 && handValue(b.player) < 21 && handValue(b.dealer) < 21 && count < MaxRounds,
                    "Mâna activă ar fi trebuit deja încheiată.");
            auto& p = calculated[static_cast<std::size_t>(candidate.currentId_ - 1)];
            require(b.wager <= p.balance, "Miză rezervată invalidă."); p.balance -= b.wager;
        }
    } else require(b.wager == 0 && b.payout == 0 && b.player.empty() && b.dealer.empty() && candidate.deck_.empty(),
                   "Stare blackjack inițială invalidă.");
    for (std::size_t i = 0; i < calculated.size(); ++i) {
        const auto& a = candidate.players_[i]; const auto& e = calculated[i];
        require(a.balance == e.balance && a.rounds == e.rounds && a.wins == e.wins && a.losses == e.losses &&
                a.pushes == e.pushes && a.wagered == e.wagered && a.paid == e.paid, "Statisticile profilului nu corespund istoricului.");
    }
    expectTag(data, "LAST");
    require(bool(data >> candidate.lastRoulette_ >> candidate.lastSlots_[0] >> candidate.lastSlots_[1] >> candidate.lastSlots_[2]) &&
            candidate.lastRoulette_ >= -1 && candidate.lastRoulette_ <= 36, "Ultimul rezultat este invalid.");
    for (int s : candidate.lastSlots_) require(s >= -1 && s <= 4, "Ultimele simboluri sunt invalide.");
    expectTag(data, "END"); data >> std::ws; require(data.eof(), "Date suplimentare în salvare.");
    candidate.rebuildIndexes();
    *this = std::move(candidate); // Aplicare tranzacțională: starea curentă rămâne intactă dacă validarea eșuează.
}
} // namespace casino
