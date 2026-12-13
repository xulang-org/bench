const std = @import("std");

fn nqSolve(n: u6) i64 {
    var l: [32]i64 = @splat(0);
    var c: [32]i64 = @splat(0);
    var r: [32]i64 = @splat(0);
    var m: [32]i64 = @splat(0);
    const y0: i64 = (@as(i64, 1) << n) - 1;
    var k: isize = 0;
    m[0] = y0;
    var cnt: i64 = 0;
    const last: isize = @as(isize, n) - 1;
    while (k >= 0) {
        const uk: usize = @intCast(k);
        const y = m[uk];
        if (y == 0) {
            k -= 1;
        } else {
            const z = y & (0 - y);
            m[uk] = y - z;
            if (k == last) {
                cnt += 1;
            } else {
                const nk = uk + 1;
                k += 1;
                l[nk] = ((l[uk] | z) << 1) & y0;
                c[nk] = c[uk] | z;
                r[nk] = (r[uk] | z) >> 1;
                m[nk] = y0 ^ (l[nk] | c[nk] | r[nk]);
            }
        }
    }
    return cnt;
}

pub fn main(init: std.process.Init) !void {
    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{nqSolve(15)});
    try writer.interface.flush();
}
