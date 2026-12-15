const std = @import("std");

const HeapItem = struct {
    freq: i32,
    nid: i32,
};

const MinHeap = struct {
    items: [256]HeapItem,
    size: usize,

    fn less(a: HeapItem, b: HeapItem) bool {
        if (a.freq != b.freq) return a.freq < b.freq;
        return a.nid < b.nid;
    }

    fn push(self: *MinHeap, freq: i32, nid: i32) void {
        var i = self.size;
        self.size += 1;
        const item = HeapItem{ .freq = freq, .nid = nid };
        while (i > 0) {
            const p = (i - 1) / 2;
            if (less(item, self.items[p])) {
                self.items[i] = self.items[p];
                i = p;
            } else break;
        }
        self.items[i] = item;
    }

    fn pop(self: *MinHeap) HeapItem {
        const top = self.items[0];
        self.size -= 1;
        const last = self.items[self.size];
        if (self.size == 0) return top;
        var i: usize = 0;
        while (i * 2 + 1 < self.size) {
            const left = i * 2 + 1;
            const right = left + 1;
            var best = left;
            if (right < self.size and less(self.items[right], self.items[left])) {
                best = right;
            }
            if (less(self.items[best], last)) {
                self.items[i] = self.items[best];
                i = best;
            } else break;
        }
        self.items[i] = last;
        return top;
    }
};

const HuffmanTree = struct {
    nodes_freq: [256]i32,
    nodes_ch: [256]i32,
    nodes_left: [256]i32,
    nodes_right: [256]i32,
    codes: [64]i32,
    code_lens: [64]i32,

    fn getCodes(self: *HuffmanTree, nid: usize, curr_code: i32, curr_len: i32) void {
        if (self.nodes_left[nid] == -1 and self.nodes_right[nid] == -1) {
            const ch: usize = @intCast(self.nodes_ch[nid]);
            self.codes[ch] = curr_code;
            self.code_lens[ch] = curr_len;
            return;
        }
        self.getCodes(@intCast(self.nodes_left[nid]), (curr_code << 1) | 0, curr_len + 1);
        self.getCodes(@intCast(self.nodes_right[nid]), (curr_code << 1) | 1, curr_len + 1);
    }
};

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const raw = try gpa.alloc(i32, 20000);
    defer gpa.free(raw);

    var seed: i64 = 123456789;
    var freqs: [64]i32 = @splat(0);
    for (0..20000) |i| {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        const c: i32 = @intFromFloat(@sqrt(@as(f64, @floatFromInt(@rem(seed, 4096)))));
        raw[i] = c;
        freqs[@intCast(c)] += 1;
    }

    var tree = HuffmanTree{
        .nodes_freq = @splat(0),
        .nodes_ch = @splat(0),
        .nodes_left = @splat(-1),
        .nodes_right = @splat(-1),
        .codes = @splat(0),
        .code_lens = @splat(0),
    };
    var node_count: usize = 0;

    var heap = MinHeap{ .items = undefined, .size = 0 };
    for (0..64) |ch| {
        if (freqs[ch] > 0) {
            const nid = node_count;
            node_count += 1;
            tree.nodes_freq[nid] = freqs[ch];
            tree.nodes_ch[nid] = @intCast(ch);
            tree.nodes_left[nid] = -1;
            tree.nodes_right[nid] = -1;
            heap.push(freqs[ch], @intCast(nid));
        }
    }

    while (heap.size > 1) {
        const item1 = heap.pop();
        const item2 = heap.pop();
        const pid = node_count;
        node_count += 1;
        tree.nodes_freq[pid] = item1.freq + item2.freq;
        tree.nodes_ch[pid] = -1;
        tree.nodes_left[pid] = item1.nid;
        tree.nodes_right[pid] = item2.nid;
        heap.push(tree.nodes_freq[pid], @intCast(pid));
    }
    const root: usize = @intCast(heap.pop().nid);
    tree.getCodes(root, 0, 0);

    const bit_buf = try gpa.alloc(u32, 10000);
    defer gpa.free(bit_buf);
    var bit_buf_len: usize = 0;
    var bit_count: usize = 0;
    var curr_word: u32 = 0;
    var curr_bits: usize = 0;

    for (raw) |b| {
        const bu: usize = @intCast(b);
        const c = tree.codes[bu];
        const l = tree.code_lens[bu];
        var bit_idx: i32 = l - 1;
        while (bit_idx >= 0) : (bit_idx -= 1) {
            const bit: u32 = @intCast((c >> @as(u5, @intCast(bit_idx))) & 1);
            curr_word = (curr_word << 1) | bit;
            curr_bits += 1;
            if (curr_bits == 32) {
                bit_buf[bit_buf_len] = curr_word;
                bit_buf_len += 1;
                curr_word = 0;
                curr_bits = 0;
            }
            bit_count += 1;
        }
    }
    if (curr_bits > 0) {
        curr_word = curr_word << @as(u5, @intCast(32 - curr_bits));
        bit_buf[bit_buf_len] = curr_word;
        bit_buf_len += 1;
    }

    var total_checksum: i64 = 0;
    for (0..50) |_| {
        var cur_node = root;
        var decoded_sum: i64 = 0;
        for (0..bit_count) |i| {
            const word_idx = i / 32;
            const bit_pos: u5 = @intCast(31 - (i % 32));
            const bit = (bit_buf[word_idx] >> bit_pos) & 1;
            if (bit == 0) {
                cur_node = @intCast(tree.nodes_left[cur_node]);
            } else {
                cur_node = @intCast(tree.nodes_right[cur_node]);
            }
            if (tree.nodes_left[cur_node] == -1 and tree.nodes_right[cur_node] == -1) {
                const ch: i64 = tree.nodes_ch[cur_node];
                decoded_sum = (decoded_sum * 33 + ch) & 0x7fffffff;
                cur_node = root;
            }
        }
        total_checksum = (total_checksum + decoded_sum) & 0x7fffffff;
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total_checksum});
    try writer.interface.flush();
}
