const std = @import("std");

const LZW_CLEAR: u32 = 256;
const LZW_EOF: u32 = 257;
const LZW_MAX_WIDTH: u32 = 12;
const LZW_MAX_CODE: u32 = 4095;
const LZW_INVALID: u32 = 65535;

const ByteBuf = struct {
    data: []u8,
    len: usize,
    alloc: std.mem.Allocator,

    fn init(alloc: std.mem.Allocator, init_cap: usize) !ByteBuf {
        const data = try alloc.alloc(u8, init_cap);
        return .{
            .data = data,
            .len = 0,
            .alloc = alloc,
        };
    }

    fn deinit(self: *ByteBuf) void {
        self.alloc.free(self.data);
    }

    fn push(self: *ByteBuf, v: u8) !void {
        if (self.len == self.data.len) {
            self.data = try self.alloc.realloc(self.data, self.data.len * 2);
        }
        self.data[self.len] = v;
        self.len += 1;
    }
};

fn emitLsb(out: *ByteBuf, code: u32, width: u32, bits: *u32, nbits: *u32) !void {
    bits.* |= code << @intCast(nbits.*);
    nbits.* += width;
    while (nbits.* >= 8) {
        try out.push(@truncate(bits.* & 0xFF));
        bits.* >>= 8;
        nbits.* -= 8;
    }
}

fn lzwEncode(alloc: std.mem.Allocator, src: []const u8) !ByteBuf {
    var out = try ByteBuf.init(alloc, src.len + 64);
    errdefer out.deinit();

    var width: u32 = 9;
    var hi: u32 = LZW_EOF;
    var overflow: u32 = @as(u32, 1) << @intCast(width);
    var bits: u32 = 0;
    var nbits: u32 = 0;

    var head: [4096]u16 = @splat(0);
    var keys: [4096]u32 = undefined;
    var vals: [4096]u16 = undefined;
    var next: [4096]u16 = undefined;
    var entry_count: u16 = 0;

    var saved: u32 = LZW_INVALID;
    var i: usize = 0;
    if (src.len > 0) {
        try emitLsb(&out, LZW_CLEAR, width, &bits, &nbits);
        saved = src[0];
        i = 1;
    }

    while (i < src.len) {
        const lit: u32 = src[i];
        const key: u32 = (saved << 8) | lit;
        const h: usize = @intCast((key *% 31) & 4095);
        var found: i32 = -1;
        var cur: u16 = head[h];
        while (cur > 0) {
            const idx: usize = cur - 1;
            if (keys[idx] == key) {
                found = @intCast(idx);
                break;
            }
            cur = next[idx];
        }
        if (found >= 0) {
            saved = vals[@intCast(found)];
            i += 1;
            continue;
        }
        try emitLsb(&out, saved, width, &bits, &nbits);
        saved = lit;
        hi += 1;
        var out_of = false;
        if (hi == overflow) {
            width += 1;
            overflow <<= 1;
        }
        if (hi == LZW_MAX_CODE) {
            try emitLsb(&out, LZW_CLEAR, width, &bits, &nbits);
            width = 9;
            hi = LZW_EOF;
            overflow = LZW_CLEAR * 2;
            @memset(&head, 0);
            entry_count = 0;
            out_of = true;
        }
        if (!out_of) {
            const idx: usize = entry_count;
            entry_count += 1;
            keys[idx] = key;
            vals[idx] = @intCast(hi);
            next[idx] = head[h];
            head[h] = entry_count;
        }
        i += 1;
    }

    if (saved != LZW_INVALID) {
        try emitLsb(&out, saved, width, &bits, &nbits);
        hi += 1;
        if (hi == overflow) {
            width += 1;
            overflow <<= 1;
        }
        if (hi == LZW_MAX_CODE) {
            try emitLsb(&out, LZW_CLEAR, width, &bits, &nbits);
            width = 9;
            hi = LZW_EOF;
            overflow = LZW_CLEAR * 2;
        }
    } else {
        try emitLsb(&out, LZW_CLEAR, width, &bits, &nbits);
    }

    try emitLsb(&out, LZW_EOF, width, &bits, &nbits);
    if (nbits > 0) {
        try out.push(@truncate(bits & 0xFF));
    }

    return out;
}

fn lzwDecode(alloc: std.mem.Allocator, src: []const u8) !ByteBuf {
    var out = try ByteBuf.init(alloc, src.len * 4 + 64);
    errdefer out.deinit();

    var width: u32 = 9;
    var hi: u32 = LZW_EOF;
    var overflow: u32 = @as(u32, 1) << @intCast(width);
    var last: u32 = LZW_INVALID;
    var bits: u32 = 0;
    var nbits: u32 = 0;
    var pos: usize = 0;

    var prefix: [4096]u16 = @splat(0);
    var suffix: [4096]u8 = @splat(0);
    var stack: [4096]u8 = undefined;

    while (true) {
        while (nbits < width) {
            if (pos >= src.len) return error.UnexpectedEof;
            bits |= @as(u32, src[pos]) << @intCast(nbits);
            pos += 1;
            nbits += 8;
        }
        const code: u32 = bits & ((@as(u32, 1) << @intCast(width)) - 1);
        bits >>= @intCast(width);
        nbits -= width;

        if (code < LZW_CLEAR) {
            try out.push(@truncate(code));
            if (last != LZW_INVALID) {
                suffix[hi] = @truncate(code);
                prefix[hi] = @intCast(last);
            }
        } else {
            if (code == LZW_CLEAR) {
                width = 9;
                hi = LZW_EOF;
                overflow = @as(u32, 1) << @intCast(width);
                last = LZW_INVALID;
                continue;
            }
            if (code == LZW_EOF) {
                break;
            }
            if (code > hi) return error.InvalidCode;

            var sp: usize = 0;
            var c: u32 = code;
            if (code == hi and last != LZW_INVALID) {
                c = last;
                while (c >= LZW_CLEAR) {
                    c = prefix[c];
                }
                stack[sp] = @truncate(c);
                sp += 1;
                c = last;
            }
            while (c >= LZW_CLEAR) {
                stack[sp] = suffix[c];
                sp += 1;
                c = prefix[c];
            }
            stack[sp] = @truncate(c);
            sp += 1;

            const first_byte: u8 = stack[sp - 1];
            while (sp > 0) {
                sp -= 1;
                try out.push(stack[sp]);
            }
            if (last != LZW_INVALID) {
                suffix[hi] = first_byte;
                prefix[hi] = @intCast(last);
            }
        }

        last = code;
        hi += 1;
        if (hi >= overflow) {
            if (width == LZW_MAX_WIDTH) {
                last = LZW_INVALID;
                hi -= 1;
            } else {
                width += 1;
                overflow <<= 1;
            }
        }
    }

    return out;
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const base = "TOBEORNOTTOBEORTOBEORNOT#";
    const payload_len = base.len * 16;
    const payload = try alloc.alloc(u8, payload_len);
    defer alloc.free(payload);

    var k: usize = 0;
    while (k < 16) : (k += 1) {
        @memcpy(payload[k * base.len ..][0..base.len], base);
    }

    var total: i64 = 0;
    var i: usize = 0;
    while (i < 2500) : (i += 1) {
        var enc = try lzwEncode(alloc, payload);
        defer enc.deinit();
        var dec = try lzwDecode(alloc, enc.data[0..enc.len]);
        defer dec.deinit();

        total += @as(i64, @intCast(enc.len)) + @as(i64, @intCast(dec.len));
        if (i == 0) {
            total += @as(i64, dec.data[0]) + @as(i64, dec.data[dec.len - 1]);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total});
    try writer.interface.flush();
}
