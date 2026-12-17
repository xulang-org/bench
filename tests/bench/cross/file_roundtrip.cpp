#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

int main() {
    constexpr size_t N = 524288;
    constexpr int ROUNDS = 32;

    std::vector<unsigned char> payload(N, 'A');
    std::vector<unsigned char> got(N);
    int64_t sum = 0;

    for (int round = 0; round < ROUNDS; ++round) {
        std::FILE* out = std::fopen("roundtrip.bin", "wb");
        if (!out || std::fwrite(payload.data(), 1, N, out) != N || std::fclose(out) != 0) {
            return 1;
        }
        std::FILE* in = std::fopen("roundtrip.bin", "rb");
        if (!in || std::fread(got.data(), 1, N, in) != N || std::fclose(in) != 0) {
            return 1;
        }
        if (payload != got) {
            return 1;
        }
        sum += got[0] + got[N / 2] + got[N - 1];
    }

    std::printf("%lld\n", static_cast<long long>(sum));
    return 0;
}
