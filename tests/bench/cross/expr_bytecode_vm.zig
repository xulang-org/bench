const std = @import("std");

const MOD_V: i64 = 1000000007;
const MASK30: i64 = 1073741823;
const BASE30: i64 = 1073741824;

const Compiler = struct {
    tk: [128]i32 = undefined,
    tv: [128]i64 = undefined,
    tlen: usize = 0,
    pos: usize = 0,
    code: [128]i32 = undefined,
    imm: [128]i64 = undefined,
    clen: usize = 0,

    fn lexExpr(c: *Compiler, s: []const u8) void {
        c.tlen = 0;
        var i: usize = 0;
        const n = s.len;
        while (i < n) {
            const b = s[i];
            if (b == 32) {
                i += 1;
            } else if (b >= 48 and b <= 57) {
                var v: i64 = 0;
                while (i < n and s[i] >= 48 and s[i] <= 57) {
                    v = (v * 10 + @as(i64, s[i] - 48)) & MASK30;
                    i += 1;
                }
                c.tk[c.tlen] = 1;
                c.tv[c.tlen] = v;
                c.tlen += 1;
            } else {
                var kind: i32 = 15;
                if (b == 120) kind = 2 else if (b == 121) kind = 3 else if (b == 122) kind = 4 else if (b == 43) kind = 5 else if (b == 45) kind = 6 else if (b == 42) kind = 7 else if (b == 47) kind = 8 else if (b == 37) kind = 9 else if (b == 38) kind = 10 else if (b == 124) kind = 11 else if (b == 94) kind = 12 else if (b == 126) kind = 13 else if (b == 40) kind = 14;
                c.tk[c.tlen] = kind;
                c.tv[c.tlen] = 0;
                c.tlen += 1;
                i += 1;
            }
        }
        c.tk[c.tlen] = 0;
        c.tv[c.tlen] = 0;
        c.tlen += 1;
        c.pos = 0;
        c.clen = 0;
    }

    fn emit(c: *Compiler, op: i32, imm: i64) void {
        c.code[c.clen] = op;
        c.imm[c.clen] = imm;
        c.clen += 1;
    }

    fn parsePrim(c: *Compiler) void {
        const t = c.tk[c.pos];
        if (t == 1) {
            c.emit(1, c.tv[c.pos]);
            c.pos += 1;
        } else if (t == 2 or t == 3 or t == 4) {
            c.emit(t, 0);
            c.pos += 1;
        } else {
            c.pos += 1;
            c.parseOr();
            c.pos += 1;
        }
    }

    fn parseUnary(c: *Compiler) void {
        const t = c.tk[c.pos];
        if (t == 6) {
            c.pos += 1;
            c.parseUnary();
            c.emit(13, 0);
        } else if (t == 13) {
            c.pos += 1;
            c.parseUnary();
            c.emit(14, 0);
        } else {
            c.parsePrim();
        }
    }

    fn parseMul(c: *Compiler) void {
        c.parseUnary();
        while (c.tk[c.pos] == 7 or c.tk[c.pos] == 8 or c.tk[c.pos] == 9) {
            const op = c.tk[c.pos];
            c.pos += 1;
            c.parseUnary();
            c.emit(op, 0);
        }
    }

    fn parseAdd(c: *Compiler) void {
        c.parseMul();
        while (c.tk[c.pos] == 5 or c.tk[c.pos] == 6) {
            const op = c.tk[c.pos];
            c.pos += 1;
            c.parseMul();
            c.emit(op, 0);
        }
    }

    fn parseAnd(c: *Compiler) void {
        c.parseAdd();
        while (c.tk[c.pos] == 10) {
            c.pos += 1;
            c.parseAdd();
            c.emit(10, 0);
        }
    }

    fn parseXor(c: *Compiler) void {
        c.parseAnd();
        while (c.tk[c.pos] == 12) {
            c.pos += 1;
            c.parseAnd();
            c.emit(12, 0);
        }
    }

    fn parseOr(c: *Compiler) void {
        c.parseXor();
        while (c.tk[c.pos] == 11) {
            c.pos += 1;
            c.parseXor();
            c.emit(11, 0);
        }
    }
};

pub fn main(init: std.process.Init) !void {
    const exprs = [16][]const u8{
        "((x + y) * (z + 7) - (x ^ y)) / ((z & 15) + 1) + (x % 97)",
        "(~x & 65535) + ((y * 13 + z) ^ (x + y + z)) - (y / 3)",
        "((x * 3 + y * 5 + z * 7) ^ (x * 11 - y)) + ((z | 255) & (x + 1023))",
        "-(x - y) + (z * (x & 255) + (y % 31)) ^ (~z & 4095)",
        "(((x + 17) * (y + 29)) % 65521) + ((z ^ (x + y)) / ((x & 7) + 1))",
        "((x | y) & (y | z) & (z | x)) + ((x ^ y ^ z) * 19) - (z % 17)",
        "(x + (y + (z + (x * 3 + (y * 5 - z))))) & 1048575",
        "((x / 5 + y / 7 + z / 11) * (x % 13 + y % 17 + 1)) ^ (x + z)",
        "((~x & 1023) * (~y & 1023) + (~z & 1023)) % 1000003",
        "(((x ^ 12345) + (y ^ 6789)) * 7) / ((z % 23) + 2) + (y & 511)",
        "(x * (y & 63) - y * (z & 63) + z * (x & 63)) ^ ((x + y) | z)",
        "((x + y + z) * (x + y + z)) / (x % 29 + y % 31 + 3) + (~(x & y) & 8191)",
        "(((x & 4095) + 1) * ((y & 4095) + 3) + ((z & 4095) + 5)) ^ (x * 17)",
        "((x - (y - (z - x))) + (y * 9 - z * 5)) % 99991 + (x & z)",
        "((x | 85) ^ (y | 170) ^ (z | 51)) + ((x + y) * 23) / ((y & 31) + 1)",
        "((((x + 3) * 5 - y) ^ (z + 11)) + ((y + 7) * (z & 127))) % 524287",
    };

    var comp = Compiler{};
    var st: [32]i64 = undefined;
    var total_insts: i64 = 0;
    var ck: i64 = 0;
    var rng: i64 = 112233445;

    for (0..160) |_| {
        for (exprs) |expr| {
            comp.lexExpr(expr);
            comp.parseOr();
            comp.emit(0, 0);

            for (0..100) |_| {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const x = rng & 65535;
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const y = rng & 65535;
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const z = rng & 65535;

                var sp: usize = 0;
                var ip: usize = 0;
                var steps: i64 = 0;
                while (true) {
                    const op = comp.code[ip];
                    if (op == 0) break;
                    steps += 1;
                    if (op == 1) {
                        st[sp] = comp.imm[ip];
                        sp += 1;
                    } else if (op == 2) {
                        st[sp] = x;
                        sp += 1;
                    } else if (op == 3) {
                        st[sp] = y;
                        sp += 1;
                    } else if (op == 4) {
                        st[sp] = z;
                        sp += 1;
                    } else if (op == 5) {
                        sp -= 1;
                        st[sp - 1] = (st[sp - 1] + st[sp]) & MASK30;
                    } else if (op == 6) {
                        sp -= 1;
                        st[sp - 1] = (st[sp - 1] - st[sp] + BASE30) & MASK30;
                    } else if (op == 7) {
                        sp -= 1;
                        st[sp - 1] = ((st[sp - 1] & 32767) * (st[sp] & 32767)) & MASK30;
                    } else if (op == 8) {
                        sp -= 1;
                        st[sp - 1] = @divTrunc(st[sp - 1], st[sp] + 1);
                    } else if (op == 9) {
                        sp -= 1;
                        st[sp - 1] = @rem(st[sp - 1], st[sp] + 1);
                    } else if (op == 10) {
                        sp -= 1;
                        st[sp - 1] = st[sp - 1] & st[sp];
                    } else if (op == 11) {
                        sp -= 1;
                        st[sp - 1] = st[sp - 1] | st[sp];
                    } else if (op == 12) {
                        sp -= 1;
                        st[sp - 1] = st[sp - 1] ^ st[sp];
                    } else if (op == 13) {
                        st[sp - 1] = (BASE30 - st[sp - 1]) & MASK30;
                    } else {
                        st[sp - 1] = st[sp - 1] ^ MASK30;
                    }
                    ip += 1;
                }
                total_insts += steps;
                ck = @rem(ck * 31 + st[sp - 1], MOD_V);
            }
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_insts, ck });
    try writer.interface.flush();
}
