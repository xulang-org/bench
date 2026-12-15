const std = @import("std");

const N: usize = 524288;
const ROUNDS: usize = 32;

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const payload = try alloc.alloc(u8, N);
    defer alloc.free(payload);
    const got = try alloc.alloc(u8, N);
    defer alloc.free(got);
    @memset(payload, 'A');

    var sum: i64 = 0;
    for (0..ROUNDS) |_| {
        const out_file = try std.Io.Dir.cwd().createFile(init.io, "roundtrip.bin", .{});
        errdefer out_file.close(init.io);
        try out_file.writeStreamingAll(init.io, payload);
        out_file.close(init.io);

        const in_file = try std.Io.Dir.cwd().openFile(init.io, "roundtrip.bin", .{});
        errdefer in_file.close(init.io);
        const n_read = try in_file.readPositionalAll(init.io, got, 0);
        in_file.close(init.io);

        if (n_read != N or !std.mem.eql(u8, payload, got)) {
            std.process.exit(1);
        }
        sum += @as(i64, got[0]) + @as(i64, got[N / 2]) + @as(i64, got[N - 1]);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{sum});
    try writer.interface.flush();
}
