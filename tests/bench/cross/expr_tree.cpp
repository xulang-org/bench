// Osprey (MIT): benchmarks/cases/exprtree; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
#include <cstdint>
#include <cstdio>
#include <memory>
#include <utility>

namespace {

enum class Op : uint8_t { Lit, Add, Mul };

struct Expr {
    Op op;
    int64_t value = 0;
    std::unique_ptr<Expr> left;
    std::unique_ptr<Expr> right;

    explicit Expr(int64_t v) : op(Op::Lit), value(v) {}
    Expr(Op o, std::unique_ptr<Expr> l, std::unique_ptr<Expr> r)
        : op(o), left(std::move(l)), right(std::move(r)) {}
};

int64_t hash_at(int64_t seed, int64_t idx) {
    return (((seed + idx) * 16807) % 2147483647 * 16807) % 2147483647;
}

std::unique_ptr<Expr> build(int64_t seed, int64_t idx, int64_t depth) {
    if (depth == 0) {
        return std::make_unique<Expr>(hash_at(seed, idx) % 1000);
    }
    auto left = build(seed, idx * 2 + 1, depth - 1);
    auto right = build(seed, idx * 2 + 2, depth - 1);
    Op op = (hash_at(seed, idx) % 2 == 0) ? Op::Add : Op::Mul;
    return std::make_unique<Expr>(op, std::move(left), std::move(right));
}

int64_t eval(const Expr* e) {
    if (e->op == Op::Lit) { return e->value; }
    int64_t left = eval(e->left.get());
    int64_t right = eval(e->right.get());
    if (e->op == Op::Add) { return (left + right) % 1000000007; }
    return (left * right) % 1000000007;
}

}  // namespace

int main() {
    int64_t total = 0;
    int64_t t = 0;
    while (t < 10) {
        std::unique_ptr<Expr> expr = build(1 + t * 7, 1, 14);
        total = (total + eval(expr.get())) % 1000000007;
        t += 1;
    }
    std::printf("%lld\n", static_cast<long long>(total));
    return 0;
}
