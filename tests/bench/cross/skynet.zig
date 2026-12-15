const std = @import("std");

const NO_PARENT: usize = std.math.maxInt(usize);
const QUEUE_CAP: usize = 2048;

const Node = struct {
    parent: std.atomic.Value(usize),
    remaining: std.atomic.Value(usize),
    sum: std.atomic.Value(i64),
};

const Task = struct {
    num: i64,
    size: i64,
    parent: usize,
};

const Pool = struct {
    queue_mu: std.Io.Mutex = .init,
    queue_cv: std.Io.Condition = .init,
    buf: [QUEUE_CAP]Task = undefined,
    head: usize = 0,
    count: usize = 0,
    closed: bool = false,

    done_mu: std.Io.Mutex = .init,
    done_cv: std.Io.Condition = .init,
    done: bool = false,

    fn pushBack(self: *Pool, t: Task) void {
        std.debug.assert(self.count < QUEUE_CAP);
        self.buf[(self.head + self.count) % QUEUE_CAP] = t;
        self.count += 1;
    }

    fn popFront(self: *Pool) ?Task {
        if (self.count == 0) return null;
        const t = self.buf[self.head];
        self.head = (self.head + 1) % QUEUE_CAP;
        self.count -= 1;
        return t;
    }
};

fn completeNode(nodes: []Node, start_idx: usize, start_val: i64, pool: *Pool, io: std.Io) void {
    var idx = start_idx;
    var val = start_val;
    while (true) {
        const node = &nodes[idx];
        _ = node.sum.fetchAdd(val, .monotonic);
        if (node.remaining.fetchSub(1, .acq_rel) != 1) {
            return;
        }
        val = node.sum.load(.acquire);
        const par = node.parent.load(.acquire);
        if (par == NO_PARENT) {
            pool.done_mu.lockUncancelable(io);
            pool.done = true;
            pool.done_cv.signal(io);
            pool.done_mu.unlock(io);
            return;
        }
        idx = par;
    }
}

fn workerFn(
    pool: *Pool,
    nodes: []Node,
    next_node: *std.atomic.Value(usize),
    div: i64,
    io: std.Io,
) void {
    var local: [128]Task = undefined;
    var local_len: usize = 0;

    while (true) {
        const task: Task = if (local_len > 0) blk: {
            local_len -= 1;
            break :blk local[local_len];
        } else blk: {
            pool.queue_mu.lockUncancelable(io);
            defer pool.queue_mu.unlock(io);
            while (true) {
                if (pool.popFront()) |t| {
                    break :blk t;
                }
                if (pool.closed) {
                    return;
                }
                pool.queue_cv.waitUncancelable(io, &pool.queue_mu);
            }
        };

        if (task.size == 1) {
            completeNode(nodes, task.parent, task.num, pool, io);
        } else {
            const sub = @divTrunc(task.size, div);
            const my_idx = next_node.fetchAdd(1, .monotonic);
            nodes[my_idx].parent.store(task.parent, .monotonic);
            nodes[my_idx].sum.store(0, .monotonic);
            nodes[my_idx].remaining.store(@intCast(div), .release);

            pool.queue_mu.lockUncancelable(io);
            var i: i64 = 0;
            while (i < div - 1) : (i += 1) {
                pool.pushBack(.{
                    .num = task.num + i * sub,
                    .size = sub,
                    .parent = my_idx,
                });
            }
            pool.queue_cv.broadcast(io);
            pool.queue_mu.unlock(io);

            local[local_len] = .{
                .num = task.num + (div - 1) * sub,
                .size = sub,
                .parent = my_idx,
            };
            local_len += 1;
        }
    }
}

fn runSkynet(alloc: std.mem.Allocator, io: std.Io, size: i64, div: i64, workers: usize) !i64 {
    const max_nodes: usize = @as(usize, @intCast(@divTrunc(size - 1, div - 1))) + 2;
    const nodes = try alloc.alloc(Node, max_nodes);
    defer alloc.free(nodes);

    for (nodes) |*n| {
        n.* = .{
            .parent = std.atomic.Value(usize).init(NO_PARENT),
            .remaining = std.atomic.Value(usize).init(0),
            .sum = std.atomic.Value(i64).init(0),
        };
    }
    nodes[0].remaining.store(1, .monotonic);

    var next_node = std.atomic.Value(usize).init(1);
    const pool = try alloc.create(Pool);
    defer alloc.destroy(pool);
    pool.* = .{};
    pool.pushBack(.{ .num = 0, .size = size, .parent = 0 });

    var handles: [16]std.Thread = undefined;
    for (0..workers) |w| {
        handles[w] = try std.Thread.spawn(.{}, workerFn, .{ pool, nodes, &next_node, div, io });
    }

    pool.done_mu.lockUncancelable(io);
    while (!pool.done) {
        pool.done_cv.waitUncancelable(io, &pool.done_mu);
    }
    pool.done_mu.unlock(io);

    pool.queue_mu.lockUncancelable(io);
    pool.closed = true;
    pool.queue_cv.broadcast(io);
    pool.queue_mu.unlock(io);

    for (0..workers) |w| {
        handles[w].join();
    }

    return nodes[0].sum.load(.acquire);
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const alloc = init.gpa;
    const workers = @min(std.Thread.getCpuCount() catch 8, 16);

    var total: i64 = 0;
    for (0..2) |_| {
        total += try runSkynet(alloc, io, 1000, 10, workers);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(io, &out_buf);
    try writer.interface.print("{d}\n", .{total});
    try writer.interface.flush();
}
