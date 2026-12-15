const std = @import("std");

const SudokuAux = struct {
    r_tbl: [2916]i32,
    c_tbl: [2916]i32,
};

fn initSudokuAux(aux: *SudokuAux) void {
    var nr: [324]i32 = @splat(0);
    for (0..9) |row| {
        for (0..9) |col| {
            for (0..9) |k| {
                const r: i32 = @intCast((row * 9 + col) * 9 + k);
                const c0: usize = row * 9 + col;
                const c1: usize = 81 + row * 9 + k;
                const c2: usize = 162 + col * 9 + k;
                const c3: usize = 243 + ((row / 3) * 3 + (col / 3)) * 9 + k;
                const base: usize = @as(usize, @intCast(r)) * 4;
                aux.c_tbl[base] = @intCast(c0);
                aux.c_tbl[base + 1] = @intCast(c1);
                aux.c_tbl[base + 2] = @intCast(c2);
                aux.c_tbl[base + 3] = @intCast(c3);
                aux.r_tbl[c0 * 9 + @as(usize, @intCast(nr[c0]))] = r;
                nr[c0] += 1;
                aux.r_tbl[c1 * 9 + @as(usize, @intCast(nr[c1]))] = r;
                nr[c1] += 1;
                aux.r_tbl[c2 * 9 + @as(usize, @intCast(nr[c2]))] = r;
                nr[c2] += 1;
                aux.r_tbl[c3 * 9 + @as(usize, @intCast(nr[c3]))] = r;
                nr[c3] += 1;
            }
        }
    }
}

fn sdUpdate(aux: *const SudokuAux, sr: *[729]i32, sc: *[324]i32, r: i32, v: i32) i32 {
    var min_sc: i32 = 10;
    var min_c: i32 = 0;
    const r_base: usize = @as(usize, @intCast(r)) * 4;
    for (0..4) |c2| {
        const col_idx: usize = @intCast(aux.c_tbl[r_base + c2]);
        sc[col_idx] += v * 128;
    }
    for (0..4) |c2| {
        const c: usize = @intCast(aux.c_tbl[r_base + c2]);
        const rc_base = c * 9;
        if (v > 0) {
            for (0..9) |j| {
                const rr: usize = @intCast(aux.r_tbl[rc_base + j]);
                sr[rr] += 1;
                if (sr[rr] == 1) {
                    const rr_base = rr * 4;
                    for (0..4) |k| {
                        const cc: usize = @intCast(aux.c_tbl[rr_base + k]);
                        sc[cc] -= 1;
                        if (sc[cc] < min_sc) {
                            min_sc = sc[cc];
                            min_c = @intCast(cc);
                        }
                    }
                }
            }
        } else {
            for (0..9) |j| {
                const rr: usize = @intCast(aux.r_tbl[rc_base + j]);
                sr[rr] -= 1;
                if (sr[rr] == 0) {
                    const rr_base = rr * 4;
                    for (0..4) |k| {
                        const cc: usize = @intCast(aux.c_tbl[rr_base + k]);
                        sc[cc] += 1;
                    }
                }
            }
        }
    }
    return (min_sc << 16) | min_c;
}

fn sdSolve(aux: *const SudokuAux, puzzle: []const u8) i64 {
    var sr: [729]i32 = @splat(0);
    var sc: [324]i32 = @splat(9);
    var cr: [81]i32 = @splat(-1);
    var cc: [81]i32 = @splat(-1);
    var out: [81]i64 = @splat(0);

    var hints: i32 = 0;
    for (0..81) |i| {
        const ch = puzzle[i];
        if (ch >= '1' and ch <= '9') {
            const a: i32 = @intCast(ch - '1');
            const r: i32 = @as(i32, @intCast(i)) * 9 + a;
            _ = sdUpdate(aux, &sr, &sc, r, 1);
            out[i] = a + 1;
            hints += 1;
        }
    }

    var depth: i32 = 0;
    var dir: i32 = 1;
    const limit: i32 = 81 - hints;
    while (depth >= 0 and depth < limit) {
        const d_idx: usize = @intCast(depth);
        if (dir == 1) {
            var m: i32 = 10;
            var min_c: i32 = 0;
            for (0..324) |c| {
                if (sc[c] < m) {
                    m = sc[c];
                    min_c = @intCast(c);
                    if (m < 2) break;
                }
            }
            if (m == 0 or m == 10) {
                if (m == 10) {
                    for (0..324) |c2| {
                        if (sc[c2] < 128) {
                            m = 0;
                            break;
                        }
                    }
                    if (m == 10) break;
                }
                if (m == 0) {
                    cr[d_idx] = -1;
                    depth -= 1;
                    dir = -1;
                    continue;
                }
            }
            cc[d_idx] = min_c;
            cr[d_idx] = -1;
        }
        const c: usize = @intCast(cc[d_idx]);
        if (dir == -1 and cr[d_idx] >= 0) {
            _ = sdUpdate(aux, &sr, &sc, aux.r_tbl[c * 9 + @as(usize, @intCast(cr[d_idx]))], -1);
        }
        var j: i32 = cr[d_idx] + 1;
        const rc_base = c * 9;
        while (j < 9) {
            if (sr[@intCast(aux.r_tbl[rc_base + @as(usize, @intCast(j))])] == 0) break;
            j += 1;
        }
        if (j < 9) {
            cr[d_idx] = j;
            const r = aux.r_tbl[rc_base + @as(usize, @intCast(j))];
            const ret = sdUpdate(aux, &sr, &sc, r, 1);
            if ((ret >> 16) == 0) {
                _ = sdUpdate(aux, &sr, &sc, r, -1);
                dir = 0;
            } else {
                depth += 1;
                dir = 1;
            }
        } else {
            cr[d_idx] = -1;
            depth -= 1;
            dir = -1;
        }
    }

    for (0..@as(usize, @intCast(depth))) |j| {
        const c: usize = @intCast(cc[j]);
        const r = aux.r_tbl[c * 9 + @as(usize, @intCast(cr[j]))];
        out[@as(usize, @intCast(@divTrunc(r, 9)))] = @rem(r, 9) + 1;
    }

    var chk: i64 = 0;
    for (0..81) |i| {
        chk = @rem(chk * 31 + out[i], 1000000007);
    }
    return chk;
}

pub fn main(init: std.process.Init) !void {
    var aux: SudokuAux = undefined;
    initSudokuAux(&aux);
    const puzzles = [_][]const u8{
        "8..........36......7..9.2...5...7.......457.....1...3...1....68..85...1..9....4..",
        "..3.2.6..9..3.5..1..18.64....81.29..7.......8..67.82....26.95..8..2.3..9..5.1.3..",
        "4.....8.5.3..........7......2.....6.....8.4......1.......6.3.7.5..2.....1.4......",
        "52...6.........7.13...........4..8..6......5...........418.........3..2...87.....",
        "6.....8.3.4.7.................5.4.7.3..2.....1.6.......2.....5.....8.6......1....",
        "48.3............71.2.......7.5....6....2..8.............1.76...3.....4......5....",
        "....14....3....2...7..........9...3.6.1.............8.2.....1.4....5.6.....7.8...",
        "......52..8.4......3...9...5.1...6..2..7........3.....6...1..........7.4.......3.",
        "6.2.5.........3.4..........43...8....1....2........7..5..27...........81...6.....",
        "1....7.9..3..2...8..96..5....53..9...1..8...26....4...3......1..4......7..7...3..",
    };

    var pow31: i64 = 1;
    for (0..81) |_| {
        pow31 = @rem(pow31 * 31, 1000000007);
    }

    var total: i64 = 0;
    for (0..20) |_| {
        for (puzzles) |puz| {
            const c = sdSolve(&aux, puz);
            total = @rem(total * pow31 + c, 1000000007);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total});
    try writer.interface.flush();
}
