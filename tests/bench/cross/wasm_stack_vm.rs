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

fn emit(ops: &mut Vec<i64>, args: &mut Vec<i64>, op: i64, arg: i64) -> usize {
    let idx = ops.len();
    ops.push(op);
    args.push(arg);
    idx
}

fn main() {
    let mut ops = Vec::with_capacity(256);
    let mut args = Vec::with_capacity(256);
    let mut fn_start = [0usize; 3];
    let fn_nparams = [1usize, 3, 2];
    let fn_nlocals = [5usize, 5, 5];

    fn_start[0] = ops.len();
    emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_LOCAL_SET, 1);
    let lbl_init = ops.len() as i64;
    emit(&mut ops, &mut args, OP_LOCAL_GET, 1); emit(&mut ops, &mut args, OP_LOCAL_GET, 0); emit(&mut ops, &mut args, OP_LT_S, 0); emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_EQ, 0);
    let br_init_end = emit(&mut ops, &mut args, OP_BR_IF, 0);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 1); emit(&mut ops, &mut args, OP_CONST, 1); emit(&mut ops, &mut args, OP_STORE, 0);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 1); emit(&mut ops, &mut args, OP_CONST, 1); emit(&mut ops, &mut args, OP_ADD, 0); emit(&mut ops, &mut args, OP_LOCAL_SET, 1);
    emit(&mut ops, &mut args, OP_BR, lbl_init);
    args[br_init_end] = ops.len() as i64;
    emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_STORE, 0);
    emit(&mut ops, &mut args, OP_CONST, 1); emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_STORE, 0);
    emit(&mut ops, &mut args, OP_CONST, 2); emit(&mut ops, &mut args, OP_LOCAL_SET, 4);
    let lbl_outer = ops.len() as i64;
    emit(&mut ops, &mut args, OP_LOCAL_GET, 4); emit(&mut ops, &mut args, OP_LOCAL_GET, 4); emit(&mut ops, &mut args, OP_MUL, 0); emit(&mut ops, &mut args, OP_LOCAL_GET, 0); emit(&mut ops, &mut args, OP_LT_S, 0); emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_EQ, 0);
    let br_outer_end = emit(&mut ops, &mut args, OP_BR_IF, 0);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 4); emit(&mut ops, &mut args, OP_LOAD, 0); emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_EQ, 0);
    let br_skip_mark = emit(&mut ops, &mut args, OP_BR_IF, 0);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 4); emit(&mut ops, &mut args, OP_LOCAL_GET, 4); emit(&mut ops, &mut args, OP_MUL, 0); emit(&mut ops, &mut args, OP_LOCAL_SET, 2);
    let lbl_inner = ops.len() as i64;
    emit(&mut ops, &mut args, OP_LOCAL_GET, 2); emit(&mut ops, &mut args, OP_LOCAL_GET, 0); emit(&mut ops, &mut args, OP_LT_S, 0); emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_EQ, 0);
    let br_inner_end = emit(&mut ops, &mut args, OP_BR_IF, 0);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 2); emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_STORE, 0);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 2); emit(&mut ops, &mut args, OP_LOCAL_GET, 4); emit(&mut ops, &mut args, OP_ADD, 0); emit(&mut ops, &mut args, OP_LOCAL_SET, 2);
    emit(&mut ops, &mut args, OP_BR, lbl_inner);
    args[br_inner_end] = ops.len() as i64;
    args[br_skip_mark] = ops.len() as i64;
    emit(&mut ops, &mut args, OP_LOCAL_GET, 4); emit(&mut ops, &mut args, OP_CONST, 1); emit(&mut ops, &mut args, OP_ADD, 0); emit(&mut ops, &mut args, OP_LOCAL_SET, 4);
    emit(&mut ops, &mut args, OP_BR, lbl_outer);
    args[br_outer_end] = ops.len() as i64;
    emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_LOCAL_SET, 3);
    emit(&mut ops, &mut args, OP_CONST, 2); emit(&mut ops, &mut args, OP_LOCAL_SET, 1);
    let lbl_sum = ops.len() as i64;
    emit(&mut ops, &mut args, OP_LOCAL_GET, 1); emit(&mut ops, &mut args, OP_LOCAL_GET, 0); emit(&mut ops, &mut args, OP_LT_S, 0); emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_EQ, 0);
    let br_sum_end = emit(&mut ops, &mut args, OP_BR_IF, 0);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 1); emit(&mut ops, &mut args, OP_LOAD, 0); emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_EQ, 0);
    let br_not_prime = emit(&mut ops, &mut args, OP_BR_IF, 0);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 3); emit(&mut ops, &mut args, OP_CONST, 31); emit(&mut ops, &mut args, OP_MUL, 0); emit(&mut ops, &mut args, OP_LOCAL_GET, 1); emit(&mut ops, &mut args, OP_ADD, 0);
    emit(&mut ops, &mut args, OP_CONST, MOD_V); emit(&mut ops, &mut args, OP_REM_S, 0); emit(&mut ops, &mut args, OP_LOCAL_SET, 3);
    args[br_not_prime] = ops.len() as i64;
    emit(&mut ops, &mut args, OP_LOCAL_GET, 1); emit(&mut ops, &mut args, OP_CONST, 1); emit(&mut ops, &mut args, OP_ADD, 0); emit(&mut ops, &mut args, OP_LOCAL_SET, 1);
    emit(&mut ops, &mut args, OP_BR, lbl_sum);
    args[br_sum_end] = ops.len() as i64;
    emit(&mut ops, &mut args, OP_LOCAL_GET, 3); emit(&mut ops, &mut args, OP_RETURN, 0);

    fn_start[1] = ops.len();
    emit(&mut ops, &mut args, OP_LOCAL_GET, 1); emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_NE, 0);
    let br_rec = emit(&mut ops, &mut args, OP_BR_IF, 0);
    emit(&mut ops, &mut args, OP_CONST, 1); emit(&mut ops, &mut args, OP_RETURN, 0);
    args[br_rec] = ops.len() as i64;
    emit(&mut ops, &mut args, OP_LOCAL_GET, 0);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 1); emit(&mut ops, &mut args, OP_CONST, 1); emit(&mut ops, &mut args, OP_SHR_S, 0);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 2);
    emit(&mut ops, &mut args, OP_CALL, 1);
    emit(&mut ops, &mut args, OP_LOCAL_TEE, 3);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 3); emit(&mut ops, &mut args, OP_MUL, 0); emit(&mut ops, &mut args, OP_LOCAL_GET, 2); emit(&mut ops, &mut args, OP_REM_S, 0); emit(&mut ops, &mut args, OP_LOCAL_SET, 4);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 1); emit(&mut ops, &mut args, OP_CONST, 1); emit(&mut ops, &mut args, OP_AND, 0); emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_EQ, 0);
    let br_even = emit(&mut ops, &mut args, OP_BR_IF, 0);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 4); emit(&mut ops, &mut args, OP_LOCAL_GET, 0); emit(&mut ops, &mut args, OP_MUL, 0); emit(&mut ops, &mut args, OP_LOCAL_GET, 2); emit(&mut ops, &mut args, OP_REM_S, 0); emit(&mut ops, &mut args, OP_LOCAL_SET, 4);
    args[br_even] = ops.len() as i64;
    emit(&mut ops, &mut args, OP_LOCAL_GET, 4); emit(&mut ops, &mut args, OP_RETURN, 0);

    fn_start[2] = ops.len();
    emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_LOCAL_SET, 3);
    emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_LOCAL_SET, 2);
    let lbl_drv = ops.len() as i64;
    emit(&mut ops, &mut args, OP_LOCAL_GET, 2); emit(&mut ops, &mut args, OP_LOCAL_GET, 1); emit(&mut ops, &mut args, OP_LT_S, 0); emit(&mut ops, &mut args, OP_CONST, 0); emit(&mut ops, &mut args, OP_EQ, 0);
    let br_drv_end = emit(&mut ops, &mut args, OP_BR_IF, 0);
    emit(&mut ops, &mut args, OP_CONST, 512); emit(&mut ops, &mut args, OP_LOCAL_GET, 2); emit(&mut ops, &mut args, OP_CONST, 17); emit(&mut ops, &mut args, OP_MUL, 0); emit(&mut ops, &mut args, OP_LOCAL_GET, 0); emit(&mut ops, &mut args, OP_ADD, 0); emit(&mut ops, &mut args, OP_CONST, 511); emit(&mut ops, &mut args, OP_AND, 0); emit(&mut ops, &mut args, OP_ADD, 0);
    emit(&mut ops, &mut args, OP_CALL, 0);
    emit(&mut ops, &mut args, OP_LOCAL_SET, 4);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 4); emit(&mut ops, &mut args, OP_LOCAL_GET, 2); emit(&mut ops, &mut args, OP_CONST, 131); emit(&mut ops, &mut args, OP_MUL, 0); emit(&mut ops, &mut args, OP_CONST, 7); emit(&mut ops, &mut args, OP_ADD, 0); emit(&mut ops, &mut args, OP_XOR, 0);
    emit(&mut ops, &mut args, OP_CONST, 1000003); emit(&mut ops, &mut args, OP_REM_S, 0); emit(&mut ops, &mut args, OP_CONST, 3); emit(&mut ops, &mut args, OP_ADD, 0);
    emit(&mut ops, &mut args, OP_CONST, 25); emit(&mut ops, &mut args, OP_LOCAL_GET, 2); emit(&mut ops, &mut args, OP_CONST, 31); emit(&mut ops, &mut args, OP_AND, 0); emit(&mut ops, &mut args, OP_ADD, 0);
    emit(&mut ops, &mut args, OP_CONST, MOD_V);
    emit(&mut ops, &mut args, OP_CALL, 1);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 4); emit(&mut ops, &mut args, OP_ADD, 0);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 3); emit(&mut ops, &mut args, OP_CONST, 37); emit(&mut ops, &mut args, OP_MUL, 0); emit(&mut ops, &mut args, OP_ADD, 0);
    emit(&mut ops, &mut args, OP_CONST, MOD_V); emit(&mut ops, &mut args, OP_REM_S, 0); emit(&mut ops, &mut args, OP_LOCAL_SET, 3);
    emit(&mut ops, &mut args, OP_LOCAL_GET, 2); emit(&mut ops, &mut args, OP_CONST, 1); emit(&mut ops, &mut args, OP_ADD, 0); emit(&mut ops, &mut args, OP_LOCAL_SET, 2);
    emit(&mut ops, &mut args, OP_BR, lbl_drv);
    args[br_drv_end] = ops.len() as i64;
    emit(&mut ops, &mut args, OP_LOCAL_GET, 3); emit(&mut ops, &mut args, OP_RETURN, 0);

    let mut stack = [0i64; 1024];
    let mut locals_mem = [0i64; 1024];
    let mut mem = [0i64; 2048];
    let mut frame_pc = [0usize; 128];
    let mut frame_base = [0usize; 128];

    let mut sp: usize = 0;
    let mut fp: usize = 0;
    let mut base: usize = 0;
    locals_mem[0] = 19;
    locals_mem[1] = 140;
    let mut pc = fn_start[2];
    let mut steps: i64 = 0;
    let result: i64;

    loop {
        let op = ops[pc];
        let arg = args[pc];
        pc += 1;
        steps += 1;
        match op {
            OP_CONST => { stack[sp] = arg; sp += 1; }
            OP_LOCAL_GET => { stack[sp] = locals_mem[base + arg as usize]; sp += 1; }
            OP_LOCAL_SET => { sp -= 1; locals_mem[base + arg as usize] = stack[sp]; }
            OP_LOCAL_TEE => { locals_mem[base + arg as usize] = stack[sp - 1]; }
            OP_ADD => { sp -= 1; stack[sp - 1] += stack[sp]; }
            OP_SUB => { sp -= 1; stack[sp - 1] -= stack[sp]; }
            OP_MUL => { sp -= 1; stack[sp - 1] *= stack[sp]; }
            OP_DIV_S => { sp -= 1; stack[sp - 1] /= stack[sp]; }
            OP_REM_S => { sp -= 1; stack[sp - 1] %= stack[sp]; }
            OP_AND => { sp -= 1; stack[sp - 1] &= stack[sp]; }
            OP_OR => { sp -= 1; stack[sp - 1] |= stack[sp]; }
            OP_XOR => { sp -= 1; stack[sp - 1] ^= stack[sp]; }
            OP_SHL => { sp -= 1; stack[sp - 1] <<= stack[sp] & 63; }
            OP_SHR_S => { sp -= 1; stack[sp - 1] >>= stack[sp] & 63; }
            OP_LT_S => { sp -= 1; stack[sp - 1] = if stack[sp - 1] < stack[sp] { 1 } else { 0 }; }
            OP_LE_S => { sp -= 1; stack[sp - 1] = if stack[sp - 1] <= stack[sp] { 1 } else { 0 }; }
            OP_EQ => { sp -= 1; stack[sp - 1] = if stack[sp - 1] == stack[sp] { 1 } else { 0 }; }
            OP_NE => { sp -= 1; stack[sp - 1] = if stack[sp - 1] != stack[sp] { 1 } else { 0 }; }
            OP_LOAD => { let a = stack[sp - 1] as usize; stack[sp - 1] = mem[a]; }
            OP_STORE => { sp -= 2; mem[stack[sp] as usize] = stack[sp + 1]; }
            OP_BR => { pc = arg as usize; }
            OP_BR_IF => { sp -= 1; if stack[sp] != 0 { pc = arg as usize; } }
            OP_CALL => {
                let c = arg as usize;
                let npar = fn_nparams[c];
                let nloc = fn_nlocals[c];
                frame_pc[fp] = pc;
                frame_base[fp] = base;
                fp += 1;
                let new_base = base + 8;
                let mut k = npar;
                while k > 0 { k -= 1; sp -= 1; locals_mem[new_base + k] = stack[sp]; }
                let mut z = npar;
                while z < nloc { locals_mem[new_base + z] = 0; z += 1; }
                base = new_base;
                pc = fn_start[c];
            }
            OP_RETURN => {
                if fp == 0 {
                    result = stack[sp - 1];
                    break;
                }
                fp -= 1;
                pc = frame_pc[fp];
                base = frame_base[fp];
            }
            _ => { result = 0; break; }
        }
    }
    println!("{}\n{}", steps, result);
}
