const std = @import("std");

fn car25519(o: *[16]i64) void {
    for (0..16) |i| {
        const c = o[i] >> 16;
        o[i] &= 65535;
        if (i < 15) {
            o[i + 1] += c;
        } else {
            o[0] += c * 38;
        }
    }
}

fn fadd(o: *[16]i64, a: *const [16]i64, b: *const [16]i64) void {
    for (0..16) |i| {
        o[i] = a[i] + b[i];
    }
}

fn fsub(o: *[16]i64, a: *const [16]i64, b: *const [16]i64) void {
    o[0] = a[0] + 130996 - b[0];
    for (1..16) |i| {
        o[i] = a[i] + 131070 - b[i];
    }
    car25519(o);
}

fn fmul(o: *[16]i64, a: *const [16]i64, b: *const [16]i64) void {
    var t: [32]i64 = @splat(0);
    for (0..16) |i| {
        const ai = a[i];
        for (0..16) |j| {
            t[i + j] += ai * b[j];
        }
    }
    for (0..16) |i| {
        o[i] = t[i] + 38 * t[i + 16];
    }
    car25519(o);
    car25519(o);
}

fn cswap(p: *[16]i64, q: *[16]i64, bit: i64) void {
    if (bit != 0) {
        for (0..16) |i| {
            const tmp = p[i];
            p[i] = q[i];
            q[i] = tmp;
        }
    }
}

fn finv(o: *[16]i64, in_v: *const [16]i64) void {
    var c: [16]i64 = in_v.*;
    var a: i32 = 253;
    while (a >= 0) : (a -= 1) {
        fmul(&c, &c, &c);
        if (a != 2 and a != 4) {
            fmul(&c, &c, in_v);
        }
    }
    o.* = c;
}

fn pack25519(o: *[32]i64, n_in: *const [16]i64) void {
    var t: [16]i64 = n_in.*;
    var m: [16]i64 = undefined;
    car25519(&t);
    car25519(&t);
    car25519(&t);
    for (0..2) |_| {
        m[0] = t[0] - 65517;
        var borrow: i64 = 0;
        if (m[0] < 0) {
            m[0] += 65536;
            borrow = 1;
        }
        for (1..15) |i| {
            m[i] = t[i] - 65535 - borrow;
            if (m[i] < 0) {
                m[i] += 65536;
                borrow = 1;
            } else {
                borrow = 0;
            }
        }
        m[15] = t[15] - 32767 - borrow;
        if (m[15] >= 0) {
            t = m;
        }
    }
    for (0..16) |i| {
        o[2 * i] = t[i] & 255;
        o[2 * i + 1] = (t[i] >> 8) & 255;
    }
}

fn x25519(q: *[32]i64, n_bytes: *const [32]i64, p_bytes: *const [32]i64, a24: *const [16]i64) void {
    var z: [32]i64 = n_bytes.*;
    z[0] &= 248;
    z[31] = (z[31] & 127) | 64;

    var x: [16]i64 = undefined;
    var a: [16]i64 = @splat(0);
    var b: [16]i64 = undefined;
    var c: [16]i64 = @splat(0);
    var d: [16]i64 = @splat(0);
    var e: [16]i64 = undefined;
    var f: [16]i64 = undefined;

    for (0..16) |i| {
        x[i] = p_bytes[2 * i] | (p_bytes[2 * i + 1] << 8);
    }
    x[15] &= 32767;
    a[0] = 1;
    b = x;
    d[0] = 1;

    var bit_i: i32 = 254;
    while (bit_i >= 0) : (bit_i -= 1) {
        const byte_idx: usize = @intCast(bit_i >> 3);
        const shift: u6 = @intCast(bit_i & 7);
        const r: i64 = (z[byte_idx] >> shift) & 1;
        cswap(&a, &b, r);
        cswap(&c, &d, r);
        fadd(&e, &a, &c);
        fsub(&a, &a, &c);
        fadd(&c, &b, &d);
        fsub(&b, &b, &d);
        fmul(&d, &e, &e);
        fmul(&f, &a, &a);
        fmul(&a, &c, &a);
        fmul(&c, &b, &e);
        fadd(&e, &a, &c);
        fsub(&a, &a, &c);
        fmul(&b, &a, &a);
        fsub(&c, &d, &f);
        fmul(&a, &c, a24);
        fadd(&a, &a, &d);
        fmul(&c, &c, &a);
        fmul(&a, &d, &f);
        fmul(&d, &b, &x);
        fmul(&b, &e, &e);
        cswap(&a, &b, r);
        cswap(&c, &d, r);
    }
    e = c;
    finv(&c, &e);
    fmul(&a, &a, &c);
    pack25519(q, &a);
}

pub fn main(init: std.process.Init) !void {
    const a24 = [_]i64{ 56129, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 };
    var k: [32]i64 = @splat(0);
    var u: [32]i64 = @splat(0);
    var out: [32]i64 = undefined;
    k[0] = 9;
    u[0] = 9;

    for (0..100) |_| {
        x25519(&out, &k, &u, &a24);
        u = k;
        k = out;
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("100\n", .{});
    for (k) |b| {
        try writer.interface.print("{x:0>2}", .{@as(u8, @intCast(b))});
    }
    try writer.interface.print("\n", .{});
    try writer.interface.flush();
}
