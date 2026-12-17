// Osprey (MIT): benchmarks/cases/binarytrees; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
#include <cstdint>
#include <cstdio>
#include <memory>
#include <utility>

namespace {

struct Tree {
    std::unique_ptr<Tree> left;
    std::unique_ptr<Tree> right;

    Tree() = default;
    Tree(std::unique_ptr<Tree> l, std::unique_ptr<Tree> r)
        : left(std::move(l)), right(std::move(r)) {}
};

std::unique_ptr<Tree> make(int64_t depth) {
    if (depth == 0) {
        return std::make_unique<Tree>();
    }
    auto left = make(depth - 1);
    auto right = make(depth - 1);
    return std::make_unique<Tree>(std::move(left), std::move(right));
}

int64_t check(const Tree* t) {
    if (!t) { return 0; }
    return 1 + check(t->left.get()) + check(t->right.get());
}

}  // namespace

int main() {
    int64_t result = 0;
    int64_t i = 0;
    while (i < 1200) {
        std::unique_ptr<Tree> tree = make(13);
        result += check(tree.get());
        i += 1;
    }
    std::printf("%lld\n", static_cast<long long>(result));
    return 0;
}
