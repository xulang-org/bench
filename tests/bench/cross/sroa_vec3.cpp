#include <array>
#include <cstddef>
#include <cstdint>
#include <cstdio>

namespace {

struct Vec3 {
    double x = 0.0;
    double y = 0.0;
    double z = 0.0;
};

}  // namespace

int main() {
    std::array<Vec3, 256> v{};
    for (size_t i = 0; i < v.size(); ++i) {
        v[i].x = static_cast<double>(i & 7);
        v[i].y = static_cast<double>((i * 3) & 7);
        v[i].z = static_cast<double>((i * 5) & 7);
    }
    double acc = 0.0;
    for (int64_t t = 0; t < 40000; ++t) {
        for (const auto& item : v) {
            acc += item.x * item.x + item.y * item.y + item.z * item.z;
        }
    }
    std::printf("%lld\n", static_cast<long long>(static_cast<int64_t>(acc)));
    return 0;
}
