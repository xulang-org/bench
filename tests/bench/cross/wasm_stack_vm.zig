const std = @import("std");

const MOD_V: i64 = 1_000_000_007;
const OP_CONST: i64 = 0;
const OP_LOCAL_GET: i64 = 1;
const OP_LOCAL_SET: i64 = 2;
const OP_LOCAL_TEE: i64 = 3;
const OP_ADD: i64 = 4;
const OP_SUB: i64 = 5;
const OP_MUL: i64 = 6;
const OP_DIV_S: i64 = 7;
const OP_REM_S: i64 = 8;
const OP_AND: i64 = 9;
const OP_OR: i64 = 10;
const OP_XOR: i64 = 11;
const OP_SHL: i64 = 12;
const OP_SHR_S: i64 = 13;
const OP_LT_S: i64 = 14;
const OP_LE_S: i64 = 15;
const OP_EQ: i64 = 16;
const OP_NE: i64 = 17;
const OP_LOAD: i64 = 18;
const OP_STORE: i64 = 19;
const OP_BR: i64 = 20;
const OP_BR_IF: i64 = 21;
const OP_CALL: i64 = 22;
const OP_RETURN: i64 = 23;

const CodeBuf = struct {
    ops: [512]i64 = undefined,
    args: [512]i64 = undefined,
    len: usize = 0,

    fn emit(self: *CodeBuf, op: i64, arg: i64) usize {
        const idx = self.len;
        self.ops[idx] = op;
        self.args[idx] = arg;
        self.len += 1;
        return idx;
    }
};

pub fn main(init: std.process.Init) !void {
    var cb = CodeBuf{};
    var fn_start = [3]usize{ 0, 0, 0 };
    const fn_nparams = [3]usize{ 1, 3, 2 };
    const fn_nlocals = [3]usize{ 5, 5, 5 };

    fn_start[0] = cb.len;
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_LOCAL_SET, 1);
    const lbl_init: i64 = @intCast(cb.len);
    _ = cb.emit(OP_LOCAL_GET, 1);
    _ = cb.emit(OP_LOCAL_GET, 0);
    _ = cb.emit(OP_LT_S, 0);
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_EQ, 0);
    const br_init_end = cb.emit(OP_BR_IF, 0);
    _ = cb.emit(OP_LOCAL_GET, 1);
    _ = cb.emit(OP_CONST, 1);
    _ = cb.emit(OP_STORE, 0);
    _ = cb.emit(OP_LOCAL_GET, 1);
    _ = cb.emit(OP_CONST, 1);
    _ = cb.emit(OP_ADD, 0);
    _ = cb.emit(OP_LOCAL_SET, 1);
    _ = cb.emit(OP_BR, lbl_init);
    cb.args[br_init_end] = @intCast(cb.len);
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_STORE, 0);
    _ = cb.emit(OP_CONST, 1);
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_STORE, 0);
    _ = cb.emit(OP_CONST, 2);
    _ = cb.emit(OP_LOCAL_SET, 4);
    const lbl_outer: i64 = @intCast(cb.len);
    _ = cb.emit(OP_LOCAL_GET, 4);
    _ = cb.emit(OP_LOCAL_GET, 4);
    _ = cb.emit(OP_MUL, 0);
    _ = cb.emit(OP_LOCAL_GET, 0);
    _ = cb.emit(OP_LT_S, 0);
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_EQ, 0);
    const br_outer_end = cb.emit(OP_BR_IF, 0);
    _ = cb.emit(OP_LOCAL_GET, 4);
    _ = cb.emit(OP_LOAD, 0);
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_EQ, 0);
    const br_skip_mark = cb.emit(OP_BR_IF, 0);
    _ = cb.emit(OP_LOCAL_GET, 4);
    _ = cb.emit(OP_LOCAL_GET, 4);
    _ = cb.emit(OP_MUL, 0);
    _ = cb.emit(OP_LOCAL_SET, 2);
    const lbl_inner: i64 = @intCast(cb.len);
    _ = cb.emit(OP_LOCAL_GET, 2);
    _ = cb.emit(OP_LOCAL_GET, 0);
    _ = cb.emit(OP_LT_S, 0);
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_EQ, 0);
    const br_inner_end = cb.emit(OP_BR_IF, 0);
    _ = cb.emit(OP_LOCAL_GET, 2);
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_STORE, 0);
    _ = cb.emit(OP_LOCAL_GET, 2);
    _ = cb.emit(OP_LOCAL_GET, 4);
    _ = cb.emit(OP_ADD, 0);
    _ = cb.emit(OP_LOCAL_SET, 2);
    _ = cb.emit(OP_BR, lbl_inner);
    cb.args[br_inner_end] = @intCast(cb.len);
    cb.args[br_skip_mark] = @intCast(cb.len);
    _ = cb.emit(OP_LOCAL_GET, 4);
    _ = cb.emit(OP_CONST, 1);
    _ = cb.emit(OP_ADD, 0);
    _ = cb.emit(OP_LOCAL_SET, 4);
    _ = cb.emit(OP_BR, lbl_outer);
    cb.args[br_outer_end] = @intCast(cb.len);
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_LOCAL_SET, 3);
    _ = cb.emit(OP_CONST, 2);
    _ = cb.emit(OP_LOCAL_SET, 1);
    const lbl_sum: i64 = @intCast(cb.len);
    _ = cb.emit(OP_LOCAL_GET, 1);
    _ = cb.emit(OP_LOCAL_GET, 0);
    _ = cb.emit(OP_LT_S, 0);
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_EQ, 0);
    const br_sum_end = cb.emit(OP_BR_IF, 0);
    _ = cb.emit(OP_LOCAL_GET, 1);
    _ = cb.emit(OP_LOAD, 0);
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_EQ, 0);
    const br_not_prime = cb.emit(OP_BR_IF, 0);
    _ = cb.emit(OP_LOCAL_GET, 3);
    _ = cb.emit(OP_CONST, 31);
    _ = cb.emit(OP_MUL, 0);
    _ = cb.emit(OP_LOCAL_GET, 1);
    _ = cb.emit(OP_ADD, 0);
    _ = cb.emit(OP_CONST, MOD_V);
    _ = cb.emit(OP_REM_S, 0);
    _ = cb.emit(OP_LOCAL_SET, 3);
    cb.args[br_not_prime] = @intCast(cb.len);
    _ = cb.emit(OP_LOCAL_GET, 1);
    _ = cb.emit(OP_CONST, 1);
    _ = cb.emit(OP_ADD, 0);
    _ = cb.emit(OP_LOCAL_SET, 1);
    _ = cb.emit(OP_BR, lbl_sum);
    cb.args[br_sum_end] = @intCast(cb.len);
    _ = cb.emit(OP_LOCAL_GET, 3);
    _ = cb.emit(OP_RETURN, 0);

    fn_start[1] = cb.len;
    _ = cb.emit(OP_LOCAL_GET, 1);
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_NE, 0);
    const br_rec = cb.emit(OP_BR_IF, 0);
    _ = cb.emit(OP_CONST, 1);
    _ = cb.emit(OP_RETURN, 0);
    cb.args[br_rec] = @intCast(cb.len);
    _ = cb.emit(OP_LOCAL_GET, 0);
    _ = cb.emit(OP_LOCAL_GET, 1);
    _ = cb.emit(OP_CONST, 1);
    _ = cb.emit(OP_SHR_S, 0);
    _ = cb.emit(OP_LOCAL_GET, 2);
    _ = cb.emit(OP_CALL, 1);
    _ = cb.emit(OP_LOCAL_TEE, 3);
    _ = cb.emit(OP_LOCAL_GET, 3);
    _ = cb.emit(OP_MUL, 0);
    _ = cb.emit(OP_LOCAL_GET, 2);
    _ = cb.emit(OP_REM_S, 0);
    _ = cb.emit(OP_LOCAL_SET, 4);
    _ = cb.emit(OP_LOCAL_GET, 1);
    _ = cb.emit(OP_CONST, 1);
    _ = cb.emit(OP_AND, 0);
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_EQ, 0);
    const br_even = cb.emit(OP_BR_IF, 0);
    _ = cb.emit(OP_LOCAL_GET, 4);
    _ = cb.emit(OP_LOCAL_GET, 0);
    _ = cb.emit(OP_MUL, 0);
    _ = cb.emit(OP_LOCAL_GET, 2);
    _ = cb.emit(OP_REM_S, 0);
    _ = cb.emit(OP_LOCAL_SET, 4);
    cb.args[br_even] = @intCast(cb.len);
    _ = cb.emit(OP_LOCAL_GET, 4);
    _ = cb.emit(OP_RETURN, 0);

    fn_start[2] = cb.len;
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_LOCAL_SET, 3);
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_LOCAL_SET, 2);
    const lbl_drv: i64 = @intCast(cb.len);
    _ = cb.emit(OP_LOCAL_GET, 2);
    _ = cb.emit(OP_LOCAL_GET, 1);
    _ = cb.emit(OP_LT_S, 0);
    _ = cb.emit(OP_CONST, 0);
    _ = cb.emit(OP_EQ, 0);
    const br_drv_end = cb.emit(OP_BR_IF, 0);
    _ = cb.emit(OP_CONST, 512);
    _ = cb.emit(OP_LOCAL_GET, 2);
    _ = cb.emit(OP_CONST, 17);
    _ = cb.emit(OP_MUL, 0);
    _ = cb.emit(OP_LOCAL_GET, 0);
    _ = cb.emit(OP_ADD, 0);
    _ = cb.emit(OP_CONST, 511);
    _ = cb.emit(OP_AND, 0);
    _ = cb.emit(OP_ADD, 0);
    _ = cb.emit(OP_CALL, 0);
    _ = cb.emit(OP_LOCAL_SET, 4);
    _ = cb.emit(OP_LOCAL_GET, 4);
    _ = cb.emit(OP_LOCAL_GET, 2);
    _ = cb.emit(OP_CONST, 131);
    _ = cb.emit(OP_MUL, 0);
    _ = cb.emit(OP_CONST, 7);
    _ = cb.emit(OP_ADD, 0);
    _ = cb.emit(OP_XOR, 0);
    _ = cb.emit(OP_CONST, 1000003);
    _ = cb.emit(OP_REM_S, 0);
    _ = cb.emit(OP_CONST, 3);
    _ = cb.emit(OP_ADD, 0);
    _ = cb.emit(OP_CONST, 25);
    _ = cb.emit(OP_LOCAL_GET, 2);
    _ = cb.emit(OP_CONST, 31);
    _ = cb.emit(OP_AND, 0);
    _ = cb.emit(OP_ADD, 0);
    _ = cb.emit(OP_CONST, MOD_V);
    _ = cb.emit(OP_CALL, 1);
    _ = cb.emit(OP_LOCAL_GET, 4);
    _ = cb.emit(OP_ADD, 0);
    _ = cb.emit(OP_LOCAL_GET, 3);
    _ = cb.emit(OP_CONST, 37);
    _ = cb.emit(OP_MUL, 0);
    _ = cb.emit(OP_ADD, 0);
    _ = cb.emit(OP_CONST, MOD_V);
    _ = cb.emit(OP_REM_S, 0);
    _ = cb.emit(OP_LOCAL_SET, 3);
    _ = cb.emit(OP_LOCAL_GET, 2);
    _ = cb.emit(OP_CONST, 1);
    _ = cb.emit(OP_ADD, 0);
    _ = cb.emit(OP_LOCAL_SET, 2);
    _ = cb.emit(OP_BR, lbl_drv);
    cb.args[br_drv_end] = @intCast(cb.len);
    _ = cb.emit(OP_LOCAL_GET, 3);
    _ = cb.emit(OP_RETURN, 0);

    var stack: [1024]i64 = @splat(0);
    var locals_mem: [1024]i64 = @splat(0);
    var mem: [2048]i64 = @splat(0);
    var frame_pc: [128]usize = @splat(0);
    var frame_base: [128]usize = @splat(0);

    var sp: usize = 0;
    var fp: usize = 0;
    var base: usize = 0;
    locals_mem[0] = 19;
    locals_mem[1] = 140;
    var pc: usize = fn_start[2];
    var steps: i64 = 0;
    var result: i64 = 0;

    while (true) {
        const op = cb.ops[pc];
        const arg = cb.args[pc];
        pc += 1;
        steps += 1;
        switch (op) {
            OP_CONST => {
                stack[sp] = arg;
                sp += 1;
            },
            OP_LOCAL_GET => {
                stack[sp] = locals_mem[base + @as(usize, @intCast(arg))];
                sp += 1;
            },
            OP_LOCAL_SET => {
                sp -= 1;
                locals_mem[base + @as(usize, @intCast(arg))] = stack[sp];
            },
            OP_LOCAL_TEE => {
                locals_mem[base + @as(usize, @intCast(arg))] = stack[sp - 1];
            },
            OP_ADD => {
                sp -= 1;
                stack[sp - 1] += stack[sp];
            },
            OP_SUB => {
                sp -= 1;
                stack[sp - 1] -= stack[sp];
            },
            OP_MUL => {
                sp -= 1;
                stack[sp - 1] *= stack[sp];
            },
            OP_DIV_S => {
                sp -= 1;
                stack[sp - 1] = @divTrunc(stack[sp - 1], stack[sp]);
            },
            OP_REM_S => {
                sp -= 1;
                stack[sp - 1] = @rem(stack[sp - 1], stack[sp]);
            },
            OP_AND => {
                sp -= 1;
                stack[sp - 1] &= stack[sp];
            },
            OP_OR => {
                sp -= 1;
                stack[sp - 1] |= stack[sp];
            },
            OP_XOR => {
                sp -= 1;
                stack[sp - 1] ^= stack[sp];
            },
            OP_SHL => {
                sp -= 1;
                const sh: u6 = @intCast(stack[sp] & 63);
                stack[sp - 1] <<= sh;
            },
            OP_SHR_S => {
                sp -= 1;
                const sh: u6 = @intCast(stack[sp] & 63);
                stack[sp - 1] >>= sh;
            },
            OP_LT_S => {
                sp -= 1;
                stack[sp - 1] = if (stack[sp - 1] < stack[sp]) 1 else 0;
            },
            OP_LE_S => {
                sp -= 1;
                stack[sp - 1] = if (stack[sp - 1] <= stack[sp]) 1 else 0;
            },
            OP_EQ => {
                sp -= 1;
                stack[sp - 1] = if (stack[sp - 1] == stack[sp]) 1 else 0;
            },
            OP_NE => {
                sp -= 1;
                stack[sp - 1] = if (stack[sp - 1] != stack[sp]) 1 else 0;
            },
            OP_LOAD => {
                stack[sp - 1] = mem[@intCast(stack[sp - 1])];
            },
            OP_STORE => {
                sp -= 2;
                mem[@intCast(stack[sp])] = stack[sp + 1];
            },
            OP_BR => {
                pc = @intCast(arg);
            },
            OP_BR_IF => {
                sp -= 1;
                if (stack[sp] != 0) pc = @intCast(arg);
            },
            OP_CALL => {
                const c: usize = @intCast(arg);
                const npar = fn_nparams[c];
                const nloc = fn_nlocals[c];
                frame_pc[fp] = pc;
                frame_base[fp] = base;
                fp += 1;
                const new_base = base + 8;
                var k: usize = npar;
                while (k > 0) {
                    k -= 1;
                    sp -= 1;
                    locals_mem[new_base + k] = stack[sp];
                }
                var z: usize = npar;
                while (z < nloc) : (z += 1) {
                    locals_mem[new_base + z] = 0;
                }
                base = new_base;
                pc = fn_start[c];
            },
            OP_RETURN => {
                if (fp == 0) {
                    result = stack[sp - 1];
                    break;
                }
                fp -= 1;
                pc = frame_pc[fp];
                base = frame_base[fp];
            },
            else => break,
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ steps, result });
    try writer.interface.flush();
}
