const std = @import("std");

const CONNS: usize = 16;
const REQ_PER_CONN: usize = 200;

fn fnvUpdate(h_init: u32, body: []const u8) u32 {
    var h = h_init;
    for (body) |b| {
        h ^= @as(u32, b);
        h *%= 16777619;
    }
    return h;
}

fn handleConn(stream: std.Io.net.Stream, io: std.Io) void {
    defer stream.close(io);
    var in_buf: [1024]u8 = undefined;
    var out_buf: [1024]u8 = undefined;
    var sr = stream.reader(io, &in_buf);
    var sw = stream.writer(io, &out_buf);
    var srv = std.http.Server.init(&sr.interface, &sw.interface);
    var req = srv.receiveHead() catch return;

    const target = req.head.target;
    const prefix = "/r/";
    const seq: usize = if (std.mem.startsWith(u8, target, prefix))
        std.fmt.parseInt(usize, target[prefix.len..], 10) catch 0
    else
        0;

    var body_buf: [64]u8 = undefined;
    const body = std.fmt.bufPrint(&body_buf, "pong-{d}\n", .{seq}) catch return;
    req.respond(body, .{
        .keep_alive = false,
        .extra_headers = &.{
            .{ .name = "content-type", .value = "text/plain" },
        },
    }) catch return;
}

fn acceptLoop(server: *std.Io.net.Server, io: std.Io, stop: *std.atomic.Value(bool)) void {
    while (!stop.load(.acquire)) {
        const stream = server.accept(io) catch break;
        if (stop.load(.acquire)) {
            stream.close(io);
            break;
        }
        const th = std.Thread.spawn(.{ .stack_size = 256 * 1024 }, handleConn, .{ stream, io }) catch {
            stream.close(io);
            continue;
        };
        th.detach();
    }
}

fn worker(addr: std.Io.net.IpAddress, io: std.Io, base: usize, out_hash: *u32) void {
    var h: u32 = 2166136261;
    var req_buf: [256]u8 = undefined;
    var want_buf: [64]u8 = undefined;
    var resp_buf: [4096]u8 = undefined;

    var i: usize = 0;
    while (i < REQ_PER_CONN) : (i += 1) {
        const seq = base + i;
        const conn = addr.connect(io, .{ .mode = .stream }) catch std.process.exit(1);
        defer conn.close(io);

        const req = std.fmt.bufPrint(
            &req_buf,
            "GET /r/{d} HTTP/1.1\r\nHost: 127.0.0.1\r\nConnection: close\r\n\r\n",
            .{seq},
        ) catch std.process.exit(1);

        var w_buf: [256]u8 = undefined;
        var sw = conn.writer(io, &w_buf);
        sw.interface.writeAll(req) catch std.process.exit(1);
        sw.interface.flush() catch std.process.exit(1);

        var total: usize = 0;
        while (total < resp_buf.len) {
            var iov: [1][]u8 = .{resp_buf[total..]};
            const n = conn.read(io, &iov) catch std.process.exit(1);
            if (n == 0) break;
            total += n;
        }
        const resp = resp_buf[0..total];
        const idx = std.mem.find(u8, resp, "\r\n\r\n") orelse std.process.exit(1);
        const body = resp[idx + 4 ..];
        const want = std.fmt.bufPrint(&want_buf, "pong-{d}\n", .{seq}) catch std.process.exit(1);
        if (!std.mem.eql(u8, body, want)) {
            std.process.exit(1);
        }
        h = fnvUpdate(h, body);
    }
    out_hash.* = h;
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const listen_addr = try std.Io.net.IpAddress.parseIp4("127.0.0.1", 0);
    var server = try listen_addr.listen(io, .{ .reuse_address = true });
    defer server.deinit(io);

    const port = server.socket.address.getPort();
    const connect_addr = try std.Io.net.IpAddress.parseIp4("127.0.0.1", port);

    var stop = std.atomic.Value(bool).init(false);
    const accept_th = try std.Thread.spawn(.{ .stack_size = 256 * 1024 }, acceptLoop, .{ &server, io, &stop });

    var results: [CONNS]u32 = @splat(0);
    var threads: [CONNS]std.Thread = undefined;
    for (0..CONNS) |w| {
        threads[w] = try std.Thread.spawn(.{}, worker, .{ connect_addr, io, w * REQ_PER_CONN, &results[w] });
    }
    for (0..CONNS) |w| {
        threads[w].join();
    }

    stop.store(true, .release);
    if (connect_addr.connect(io, .{ .mode = .stream })) |wake| {
        wake.close(io);
    } else |_| {}
    accept_th.join();

    var sum: u64 = 0;
    for (results) |h| {
        sum += @as(u64, h);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ CONNS * REQ_PER_CONN, sum });
    try writer.interface.flush();
}
