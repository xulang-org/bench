const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = std.heap.page_allocator;
    const n: usize = 160;
    const rounds: i64 = 30;
    const a = try alloc.alloc(f64, n * n);
    defer alloc.free(a);
    const b = try alloc.alloc(f64, n);
    defer alloc.free(b);
    const y = try alloc.alloc(f64, n);
    defer alloc.free(y);
    const x = try alloc.alloc(f64, n);
    defer alloc.free(x);

    var diag_sum: f64 = 0.0;
    var sol_sum: f64 = 0.0;
    var r: i64 = 0;
    while (r < rounds) : (r += 1) {
        var i: usize = 0;
        while (i < n) : (i += 1) {
            const ii: i64 = @intCast(i);
            b[i] = 1.0 + @as(f64, @floatFromInt(@rem(ii + r, 11))) * 0.1;
            var j: usize = 0;
            while (j < i) : (j += 1) {
                const jj: i64 = @intCast(j);
                const v = @as(f64, @floatFromInt(@rem(ii * 31 + jj * 17 + r * 13, 29) - 14)) * 0.002;
                a[i * n + j] = v;
                a[j * n + i] = v;
            }
            a[i * n + i] = 10.0 + @as(f64, @floatFromInt(@rem(ii * 7 + r * 3, 19))) * 0.1;
        }

        i = 0;
        while (i < n) : (i += 1) {
            const row_i = i * n;
            var j: usize = 0;
            while (j < i) : (j += 1) {
                const row_j = j * n;
                var s = a[row_i + j];
                var k: usize = 0;
                while (k < j) : (k += 1) {
                    s -= a[row_i + k] * a[row_j + k];
                }
                a[row_i + j] = s / a[row_j + j];
            }
            var s = a[row_i + i];
            var k: usize = 0;
            while (k < i) : (k += 1) {
                const v = a[row_i + k];
                s -= v * v;
            }
            a[row_i + i] = @sqrt(s);
        }

        i = 0;
        while (i < n) : (i += 1) {
            const row_i = i * n;
            var s = b[i];
            var k: usize = 0;
            while (k < i) : (k += 1) {
                s -= a[row_i + k] * y[k];
            }
            y[i] = s / a[row_i + i];
        }

        var ib: i64 = @as(i64, @intCast(n)) - 1;
        while (ib >= 0) : (ib -= 1) {
            const iu: usize = @intCast(ib);
            var s = y[iu];
            var k: usize = iu + 1;
            while (k < n) : (k += 1) {
                s -= a[k * n + iu] * x[k];
            }
            x[iu] = s / a[iu * n + iu];
        }

        i = 0;
        while (i < n) : (i += 1) {
            diag_sum += a[i * n + i];
            sol_sum += @abs(x[i]);
        }
    }

    var out_buf: [256]u8 = undefined;
    var w = std.Io.File.stdout().writer(init.io, &out_buf);
    const q1: i64 = @intFromFloat(@floor(diag_sum * 100.0 + 0.5));
    const q2: i64 = @intFromFloat(@floor(sol_sum * 1000.0 + 0.5));
    try w.interface.print("{d}\n{d}\n", .{ q1, q2 });
    try w.interface.flush();
}
