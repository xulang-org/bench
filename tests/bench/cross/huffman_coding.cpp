#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <vector>

struct HeapItem {
    int freq;
    int nid;
};

static inline bool heap_less(const HeapItem& a, const HeapItem& b) {
    if (a.freq != b.freq) return a.freq < b.freq;
    return a.nid < b.nid;
}

struct MinHeap {
    std::array<HeapItem, 256> items{};
    int size = 0;

    void push(int freq, int nid) {
        int i = size++;
        HeapItem item{freq, nid};
        while (i > 0) {
            int p = (i - 1) / 2;
            if (heap_less(item, items[p])) {
                items[i] = items[p];
                i = p;
            } else {
                break;
            }
        }
        items[i] = item;
    }

    HeapItem pop() {
        HeapItem top = items[0];
        HeapItem last = items[--size];
        if (size == 0) return top;
        int i = 0;
        while (i * 2 + 1 < size) {
            int left = i * 2 + 1;
            int right = left + 1;
            int best = left;
            if (right < size && heap_less(items[right], items[left])) {
                best = right;
            }
            if (heap_less(items[best], last)) {
                items[i] = items[best];
                i = best;
            } else {
                break;
            }
        }
        items[i] = last;
        return top;
    }
};

struct HuffmanTree {
    std::array<int, 256> nodes_freq{};
    std::array<int, 256> nodes_ch{};
    std::array<int, 256> nodes_left{};
    std::array<int, 256> nodes_right{};
    int node_count = 0;

    std::array<int, 64> codes{};
    std::array<int, 64> code_lens{};

    void get_codes(int nid, int curr_code, int curr_len) {
        if (nodes_left[nid] == -1 && nodes_right[nid] == -1) {
            int ch = nodes_ch[nid];
            codes[ch] = curr_code;
            code_lens[ch] = curr_len;
            return;
        }
        get_codes(nodes_left[nid], (curr_code << 1) | 0, curr_len + 1);
        get_codes(nodes_right[nid], (curr_code << 1) | 1, curr_len + 1);
    }
};

int main() {
    std::vector<int> raw(20000);
    int64_t seed = 123456789;
    std::array<int, 64> freqs{};
    for (int i = 0; i < 20000; i++) {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        int c = static_cast<int>(std::sqrt(static_cast<double>(seed % 4096)));
        raw[i] = c;
        freqs[c]++;
    }

    HuffmanTree tree;
    MinHeap heap;
    for (int ch = 0; ch < 64; ch++) {
        if (freqs[ch] > 0) {
            int nid = tree.node_count++;
            tree.nodes_freq[nid] = freqs[ch];
            tree.nodes_ch[nid] = ch;
            tree.nodes_left[nid] = -1;
            tree.nodes_right[nid] = -1;
            heap.push(freqs[ch], nid);
        }
    }

    while (heap.size > 1) {
        HeapItem item1 = heap.pop();
        HeapItem item2 = heap.pop();
        int pid = tree.node_count++;
        tree.nodes_freq[pid] = item1.freq + item2.freq;
        tree.nodes_ch[pid] = -1;
        tree.nodes_left[pid] = item1.nid;
        tree.nodes_right[pid] = item2.nid;
        heap.push(tree.nodes_freq[pid], pid);
    }
    int root = heap.pop().nid;
    tree.get_codes(root, 0, 0);

    std::vector<uint32_t> bit_buf;
    bit_buf.reserve(10000);
    int bit_count = 0;
    uint32_t curr_word = 0;
    int curr_bits = 0;

    for (int i = 0; i < 20000; i++) {
        int b = raw[i];
        int c = tree.codes[b];
        int l = tree.code_lens[b];
        for (int bit_idx = l - 1; bit_idx >= 0; bit_idx--) {
            uint32_t bit = static_cast<uint32_t>((c >> bit_idx) & 1);
            curr_word = (curr_word << 1) | bit;
            curr_bits++;
            if (curr_bits == 32) {
                bit_buf.push_back(curr_word);
                curr_word = 0;
                curr_bits = 0;
            }
            bit_count++;
        }
    }
    if (curr_bits > 0) {
        curr_word = curr_word << (32 - curr_bits);
        bit_buf.push_back(curr_word);
    }

    int64_t total_checksum = 0;
    for (int round = 0; round < 50; round++) {
        int cur_node = root;
        int64_t decoded_sum = 0;
        for (int i = 0; i < bit_count; i++) {
            int word_idx = i / 32;
            int bit_pos = 31 - (i % 32);
            uint32_t bit = (bit_buf[word_idx] >> bit_pos) & 1U;
            if (bit == 0) {
                cur_node = tree.nodes_left[cur_node];
            } else {
                cur_node = tree.nodes_right[cur_node];
            }
            if (tree.nodes_left[cur_node] == -1 && tree.nodes_right[cur_node] == -1) {
                int ch = tree.nodes_ch[cur_node];
                decoded_sum = (decoded_sum * 33 + ch) & 0x7fffffff;
                cur_node = root;
            }
        }
        total_checksum = (total_checksum + decoded_sum) & 0x7fffffff;
    }

    std::printf("%lld\n", static_cast<long long>(total_checksum));
    return 0;
}
