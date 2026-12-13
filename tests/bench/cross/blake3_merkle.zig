const std = @import("std");

const B3_IV = [8]u32{
    0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
    0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19,
};

const MSG_PERM = [16]usize{
    2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8,
};

inline fn b3G(st: *[16]u32, a: usize, b: usize, c: usize, d: usize, mx: u32, my: u32) void {
    st[a] = st[a] +% st[b] +% mx;
    st[d] = std.math.rotr(u32, st[d] ^ st[a], 16);
    st[c] = st[c] +% st[d];
    st[b] = std.math.rotr(u32, st[b] ^ st[c], 12);
    st[a] = st[a] +% st[b] +% my;
    st[d] = std.math.rotr(u32, st[d] ^ st[a], 8);
    st[c] = st[c] +% st[d];
    st[b] = std.math.rotr(u32, st[b] ^ st[c], 7);
}

fn b3Compress(cv: [8]u32, m: *[16]u32, counter: u64, block_len: u32, flags: u32) [8]u32 {
    var st: [16]u32 = undefined;
    var mtmp: [16]u32 = undefined;
    var i: usize = 0;
    while (i < 8) : (i += 1) {
        st[i] = cv[i];
    }
    st[8] = B3_IV[0];
    st[9] = B3_IV[1];
    st[10] = B3_IV[2];
    st[11] = B3_IV[3];
    st[12] = @truncate(counter);
    st[13] = @truncate(counter >> 32);
    st[14] = block_len;
    st[15] = flags;

    var r: usize = 0;
    while (r < 7) : (r += 1) {
        b3G(&st, 0, 4, 8, 12, m[0], m[1]);
        b3G(&st, 1, 5, 9, 13, m[2], m[3]);
        b3G(&st, 2, 6, 10, 14, m[4], m[5]);
        b3G(&st, 3, 7, 11, 15, m[6], m[7]);
        b3G(&st, 0, 5, 10, 15, m[8], m[9]);
        b3G(&st, 1, 6, 11, 12, m[10], m[11]);
        b3G(&st, 2, 7, 8, 13, m[12], m[13]);
        b3G(&st, 3, 4, 9, 14, m[14], m[15]);
        if (r < 6) {
            var k: usize = 0;
            while (k < 16) : (k += 1) {
                mtmp[k] = m[MSG_PERM[k]];
            }
            m.* = mtmp;
        }
    }
    var out: [8]u32 = undefined;
    i = 0;
    while (i < 8) : (i += 1) {
        out[i] = st[i] ^ st[i + 8];
    }
    return out;
}

pub fn main(init: std.process.Init) !void {
    const alloc = std.heap.page_allocator;
    const buf_len: usize = 32768;
    const n_chunks: usize = buf_len / 1024;
    const rounds: usize = 60;
    const buf = try alloc.alloc(u8, buf_len);
    defer alloc.free(buf);
    var i: usize = 0;
    while (i < buf_len) : (i += 1) {
        buf[i] = @truncate((i * 31 + 17) & 255);
    }

    var last_cv: [8]u32 = B3_IV;
    var m: [16]u32 = undefined;
    var cv_stack: [64][8]u32 = undefined;
    var total_chunks: i64 = 0;

    var r: usize = 0;
    while (r < rounds) : (r += 1) {
        var k: usize = 0;
        while (k < 8) : (k += 1) {
            const w = last_cv[k];
            const pos = (r * 997 + k * 4099) % (buf_len - 4);
            buf[pos] ^= @truncate(w);
            buf[pos + 1] ^= @truncate(w >> 8);
            buf[pos + 2] ^= @truncate(w >> 16);
            buf[pos + 3] ^= @truncate(w >> 24);
        }
        var sp: usize = 0;
        var cidx: usize = 0;
        while (cidx < n_chunks) : (cidx += 1) {
            var cv: [8]u32 = B3_IV;
            const base = cidx * 1024;
            var blk: usize = 0;
            while (blk < 16) : (blk += 1) {
                const off = base + blk * 64;
                var wi: usize = 0;
                while (wi < 16) : (wi += 1) {
                    const bo = off + wi * 4;
                    m[wi] = @as(u32, buf[bo]) |
                        (@as(u32, buf[bo + 1]) << 8) |
                        (@as(u32, buf[bo + 2]) << 16) |
                        (@as(u32, buf[bo + 3]) << 24);
                }
                var fl: u32 = 0;
                if (blk == 0) fl |= 1;
                if (blk == 15) fl |= 2;
                cv = b3Compress(cv, &m, @intCast(cidx), 64, fl);
            }
            var total = cidx + 1;
            while ((total & 1) == 0 and sp > 0) {
                sp -= 1;
                k = 0;
                while (k < 8) : (k += 1) {
                    m[k] = cv_stack[sp][k];
                    m[k + 8] = cv[k];
                }
                var fl: u32 = 4;
                if (cidx == n_chunks - 1 and sp == 0) fl |= 8;
                cv = b3Compress(B3_IV, &m, 0, 64, fl);
                total >>= 1;
            }
            cv_stack[sp] = cv;
            sp += 1;
        }
        while (sp > 1) {
            sp -= 1;
            const right = cv_stack[sp];
            sp -= 1;
            const left = cv_stack[sp];
            k = 0;
            while (k < 8) : (k += 1) {
                m[k] = left[k];
                m[k + 8] = right[k];
            }
            const fl: u32 = 4 | (if (sp == 0) @as(u32, 8) else @as(u32, 0));
            cv_stack[sp] = b3Compress(B3_IV, &m, 0, 64, fl);
            sp += 1;
        }
        last_cv = cv_stack[0];
        total_chunks += @intCast(n_chunks);
    }

    const digits = "0123456789abcdef";
    var hex: [64]u8 = undefined;
    var w: usize = 0;
    while (w < 8) : (w += 1) {
        const v = last_cv[w];
        const bs = [4]u8{
            @truncate(v),
            @truncate(v >> 8),
            @truncate(v >> 16),
            @truncate(v >> 24),
        };
        var bi: usize = 0;
        while (bi < 4) : (bi += 1) {
            hex[w * 8 + bi * 2] = digits[(bs[bi] >> 4) & 15];
            hex[w * 8 + bi * 2 + 1] = digits[bs[bi] & 15];
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{s}\n", .{ total_chunks, hex[0..64] });
    try writer.interface.flush();
}
