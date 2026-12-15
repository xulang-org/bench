const std = @import("std");

const MASK32: u64 = 4294967295;

inline fn rotr32(x: u64, comptime n: u6) u64 {
    return ((x >> n) | ((x << (32 - n)) & MASK32)) & MASK32;
}

fn sha256Block(state: *[8]u64, blk: []const u64, off: usize, w: *[64]u64, kv: *const [64]u64) void {
    for (0..16) |t| {
        const j = off + t * 4;
        w[t] = (blk[j] << 24) | (blk[j + 1] << 16) | (blk[j + 2] << 8) | blk[j + 3];
    }
    for (16..64) |t| {
        const w15 = w[t - 15];
        const w2 = w[t - 2];
        const s0 = rotr32(w15, 7) ^ rotr32(w15, 18) ^ (w15 >> 3);
        const s1 = rotr32(w2, 17) ^ rotr32(w2, 19) ^ (w2 >> 10);
        w[t] = (w[t - 16] + s0 + w[t - 7] + s1) & MASK32;
    }
    var a = state[0];
    var b = state[1];
    var c = state[2];
    var d = state[3];
    var e = state[4];
    var f = state[5];
    var g = state[6];
    var h = state[7];
    for (0..64) |t| {
        const bs1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
        const ch = (e & f) ^ ((e ^ MASK32) & g);
        const temp1 = (h + bs1 + ch + kv[t] + w[t]) & MASK32;
        const bs0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
        const maj = (a & b) ^ (a & c) ^ (b & c);
        const temp2 = (bs0 + maj) & MASK32;
        h = g;
        g = f;
        f = e;
        e = (d + temp1) & MASK32;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & MASK32;
    }
    state[0] = (state[0] + a) & MASK32;
    state[1] = (state[1] + b) & MASK32;
    state[2] = (state[2] + c) & MASK32;
    state[3] = (state[3] + d) & MASK32;
    state[4] = (state[4] + e) & MASK32;
    state[5] = (state[5] + f) & MASK32;
    state[6] = (state[6] + g) & MASK32;
    state[7] = (state[7] + h) & MASK32;
}

fn sha256Compute(
    msg: []const u64,
    mlen: usize,
    state: *[8]u64,
    pad: *[128]u64,
    w: *[64]u64,
    kv: *const [64]u64,
    iv: *const [8]u64,
    out: *[32]u64,
) void {
    state.* = iv.*;
    var pos: usize = 0;
    while (pos + 64 <= mlen) {
        sha256Block(state, msg, pos, w, kv);
        pos += 64;
    }
    const rem = mlen - pos;
    for (0..rem) |pi| {
        pad[pi] = msg[pos + pi];
    }
    pad[rem] = 128;
    const total_len: usize = if (rem >= 56) 128 else 64;
    for (rem + 1..total_len - 8) |pi| {
        pad[pi] = 0;
    }
    const bitlen: u64 = @as(u64, @intCast(mlen)) * 8;
    for (0..8) |bi| {
        const shift: u6 = @intCast((7 - bi) * 8);
        pad[total_len - 8 + bi] = (bitlen >> shift) & 255;
    }
    sha256Block(state, pad, 0, w, kv);
    if (total_len == 128) sha256Block(state, pad, 64, w, kv);
    for (0..8) |i| {
        const sv = state[i];
        out[i * 4] = (sv >> 24) & 255;
        out[i * 4 + 1] = (sv >> 16) & 255;
        out[i * 4 + 2] = (sv >> 8) & 255;
        out[i * 4 + 3] = sv & 255;
    }
}

fn hmacSha256(
    key: []const u64,
    klen: usize,
    msg: []const u64,
    mlen: usize,
    ipad: *[64]u64,
    opad: *[64]u64,
    inner_buf: *[256]u64,
    outer_buf: *[256]u64,
    inner_hash: *[32]u64,
    state: *[8]u64,
    pad: *[128]u64,
    w: *[64]u64,
    kv: *const [64]u64,
    iv: *const [8]u64,
    out: *[32]u64,
) void {
    for (0..64) |i| {
        const kb = if (i < klen) key[i] else 0;
        ipad[i] = kb ^ 54;
        opad[i] = kb ^ 92;
        inner_buf[i] = ipad[i];
        outer_buf[i] = opad[i];
    }
    for (0..mlen) |i| {
        inner_buf[64 + i] = msg[i];
    }
    sha256Compute(inner_buf, 64 + mlen, state, pad, w, kv, iv, inner_hash);
    for (0..32) |i| {
        outer_buf[64 + i] = inner_hash[i];
    }
    sha256Compute(outer_buf, 96, state, pad, w, kv, iv, out);
}

fn pushLit(buf: []u64, len: *usize, s: []const u8) void {
    for (s) |ch| {
        buf[len.*] = ch;
        len.* += 1;
    }
}

fn pushNd(buf: []u64, len: *usize, v: i64, digits: usize) void {
    var tmp: [8]u64 = undefined;
    var x = v;
    var i = digits;
    while (i > 0) {
        i -= 1;
        tmp[i] = 48 + @as(u64, @intCast(@rem(x, 10)));
        x = @divTrunc(x, 10);
    }
    for (0..digits) |j| {
        buf[len.*] = tmp[j];
        len.* += 1;
    }
}

pub fn main(init: std.process.Init) !void {
    const iv = [8]u64{
        1779033703, 3144134277, 1013904242, 2773480762,
        1359893119, 2600822924, 528734635,  1541459225,
    };
    const kv = [64]u64{
        1116352408, 1899447441, 3049323471, 3921009573, 961987163,  1508970993, 2453635748, 2870763221,
        3624381080, 310598401,  607225278,  1426881987, 1925078388, 2162078206, 2614888103, 3248222580,
        3835390401, 4022224774, 264347078,  604807628,  770255983,  1249150122, 1555081692, 1996064986,
        2554220882, 2821834349, 2952996808, 3210313671, 3336571891, 3584528711, 113926993,  338241895,
        666307205,  773529912,  1294757372, 1396182291, 1695183700, 1986661051, 2177026350, 2456956037,
        2730485921, 2820302411, 3259730800, 3345764771, 3516065817, 3600352804, 4094571909, 275423344,
        430227734,  506948616,  659060556,  883997877,  958139571,  1322822218, 1537002063, 1747873779,
        1955562222, 2024104815, 2227730452, 2361852424, 2428436474, 2756734187, 3204031479, 3329325298,
    };

    var state: [8]u64 = undefined;
    var w: [64]u64 = undefined;
    var pad: [128]u64 = undefined;
    var ipad: [64]u64 = undefined;
    var opad: [64]u64 = undefined;
    var inner_buf: [256]u64 = undefined;
    var outer_buf: [256]u64 = undefined;
    var inner_hash: [32]u64 = undefined;
    var dk: [32]u64 = undefined;
    var u_buf: [32]u64 = undefined;
    var acc: [32]u64 = @splat(0);
    var pw: [64]u64 = undefined;
    var salt: [64]u64 = undefined;
    var key: [64]u64 = undefined;
    var msg: [128]u64 = undefined;
    var ops: i64 = 0;

    var i: i64 = 0;
    while (i < 80) : (i += 1) {
        var pw_len: usize = 0;
        var salt_len: usize = 0;
        pushLit(&pw, &pw_len, "xu-pass-");
        pushNd(&pw, &pw_len, i, 3);
        pushLit(&pw, &pw_len, "-secret");

        pushLit(&salt, &salt_len, "salt-");
        pushNd(&salt, &salt_len, i * 7, 4);
        pushLit(&salt, &salt_len, "-v1");
        salt[salt_len] = 0;
        salt_len += 1;
        salt[salt_len] = 0;
        salt_len += 1;
        salt[salt_len] = 0;
        salt_len += 1;
        salt[salt_len] = 1;
        salt_len += 1;

        hmacSha256(&pw, pw_len, &salt, salt_len, &ipad, &opad, &inner_buf, &outer_buf, &inner_hash, &state, &pad, &w, &kv, &iv, &u_buf);
        dk = u_buf;
        for (1..1000) |_| {
            hmacSha256(&pw, pw_len, &u_buf, 32, &ipad, &opad, &inner_buf, &outer_buf, &inner_hash, &state, &pad, &w, &kv, &iv, &u_buf);
            for (0..32) |bi| {
                dk[bi] ^= u_buf[bi];
            }
        }
        for (0..32) |bi| {
            acc[bi] ^= dk[bi];
        }
        ops += 1;
    }

    i = 0;
    while (i < 200) : (i += 1) {
        var klen: usize = 0;
        var mlen: usize = 0;
        pushLit(&key, &klen, "jwt-hmac-key-");
        pushNd(&key, &klen, @rem(i, 16), 2);

        pushLit(&msg, &mlen, "eyJhbGciOiJIUzI1NiJ9.sub=user_");
        pushNd(&msg, &mlen, i, 4);
        pushLit(&msg, &mlen, "&seq=");
        pushNd(&msg, &mlen, i * 37, 5);

        hmacSha256(&key, klen, &msg, mlen, &ipad, &opad, &inner_buf, &outer_buf, &inner_hash, &state, &pad, &w, &kv, &iv, &u_buf);
        for (0..32) |bi| {
            acc[bi] ^= u_buf[bi];
        }
        ops += 1;
    }

    var hex_out: [64]u8 = undefined;
    const hex_chars = "0123456789abcdef";
    for (0..32) |idx| {
        const b: u8 = @intCast(acc[idx]);
        hex_out[idx * 2] = hex_chars[b >> 4];
        hex_out[idx * 2 + 1] = hex_chars[b & 0xf];
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{s}\n", .{ ops, hex_out });
    try writer.interface.flush();
}
