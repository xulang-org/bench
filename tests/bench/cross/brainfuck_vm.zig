const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const prog = ",+++++++++++++[>+++++++++++++++++++++++++++++++++++++[>+++++++++++++++++++++++++++++++[>+++++++++++++++++++[>+++>+++++<<-]<-]<-]>>>.>.<<<<<[>>>>+>>+<<<<<<-]>>>>>>[<<<<<<+>>>>>>-]<<.<<<<-]";

    var ops: [256]u8 = undefined;
    var jmp: [256]usize = @splat(0);
    var st: [256]usize = undefined;
    var n: usize = 0;
    for (prog) |c| {
        if (c == '>' or c == '<' or c == '+' or c == '-' or c == '.' or c == ',' or c == '[' or c == ']') {
            ops[n] = c;
            jmp[n] = 0;
            n += 1;
        }
    }

    var sp: usize = 0;
    for (0..n) |i| {
        if (ops[i] == '[') {
            st[sp] = i;
            sp += 1;
        } else if (ops[i] == ']') {
            sp -= 1;
            const j = st[sp];
            jmp[j] = i;
            jmp[i] = j;
        }
    }

    const tape = try alloc.alloc(i64, 30000);
    defer alloc.free(tape);

    var out_cnt: i64 = 0;
    var s1: i64 = 0;
    var s2: i64 = 0;
    var seed: i64 = 1;
    while (seed <= 4) : (seed += 1) {
        @memset(tape, 0);
        var pc: usize = 0;
        var dp: usize = 0;
        var ip: i64 = 0;
        while (pc < n) {
            const op = ops[pc];
            if (op == '>') {
                dp += 1;
            } else if (op == '<') {
                dp -= 1;
            } else if (op == '+') {
                tape[dp] = (tape[dp] + 1) & 255;
            } else if (op == '-') {
                tape[dp] = (tape[dp] + 255) & 255;
            } else if (op == '.') {
                const b = tape[dp];
                out_cnt += 1;
                s1 = @rem(s1 + b, 255);
                s2 = @rem(s2 + s1, 255);
            } else if (op == ',') {
                if (ip == 0) {
                    tape[dp] = seed;
                    ip = 1;
                } else {
                    tape[dp] = 0;
                }
            } else if (op == '[') {
                if (tape[dp] == 0) {
                    pc = jmp[pc];
                }
            } else if (op == ']') {
                if (tape[dp] != 0) {
                    pc = jmp[pc];
                }
            }
            pc += 1;
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ out_cnt, (s2 << 8) | s1 });
    try writer.interface.flush();
}
