#include <stdint.h>
#include <stdio.h>

enum {
    MOD_V = 1000000007,
    OP_CONST = 0, OP_LOCAL_GET = 1, OP_LOCAL_SET = 2, OP_LOCAL_TEE = 3,
    OP_ADD = 4, OP_SUB = 5, OP_MUL = 6, OP_DIV_S = 7, OP_REM_S = 8,
    OP_AND = 9, OP_OR = 10, OP_XOR = 11, OP_SHL = 12, OP_SHR_S = 13,
    OP_LT_S = 14, OP_LE_S = 15, OP_EQ = 16, OP_NE = 17,
    OP_LOAD = 18, OP_STORE = 19, OP_BR = 20, OP_BR_IF = 21,
    OP_CALL = 22, OP_RETURN = 23
};

static int64_t g_ops[512];
static int64_t g_args[512];
static int64_t g_len = 0;

static int64_t emit(int64_t op, int64_t arg) {
    int64_t idx = g_len;
    g_ops[idx] = op;
    g_args[idx] = arg;
    g_len += 1;
    return idx;
}

int main(void) {
    int64_t fn_start[3] = {0, 0, 0};
    int64_t fn_nparams[3] = {1, 3, 2};
    int64_t fn_nlocals[3] = {5, 5, 5};

    fn_start[0] = g_len;
    emit(OP_CONST, 0); emit(OP_LOCAL_SET, 1);
    int64_t lbl_init = g_len;
    emit(OP_LOCAL_GET, 1); emit(OP_LOCAL_GET, 0); emit(OP_LT_S, 0); emit(OP_CONST, 0); emit(OP_EQ, 0);
    int64_t br_init_end = emit(OP_BR_IF, 0);
    emit(OP_LOCAL_GET, 1); emit(OP_CONST, 1); emit(OP_STORE, 0);
    emit(OP_LOCAL_GET, 1); emit(OP_CONST, 1); emit(OP_ADD, 0); emit(OP_LOCAL_SET, 1);
    emit(OP_BR, lbl_init);
    g_args[br_init_end] = g_len;
    emit(OP_CONST, 0); emit(OP_CONST, 0); emit(OP_STORE, 0);
    emit(OP_CONST, 1); emit(OP_CONST, 0); emit(OP_STORE, 0);
    emit(OP_CONST, 2); emit(OP_LOCAL_SET, 4);
    int64_t lbl_outer = g_len;
    emit(OP_LOCAL_GET, 4); emit(OP_LOCAL_GET, 4); emit(OP_MUL, 0); emit(OP_LOCAL_GET, 0); emit(OP_LT_S, 0); emit(OP_CONST, 0); emit(OP_EQ, 0);
    int64_t br_outer_end = emit(OP_BR_IF, 0);
    emit(OP_LOCAL_GET, 4); emit(OP_LOAD, 0); emit(OP_CONST, 0); emit(OP_EQ, 0);
    int64_t br_skip_mark = emit(OP_BR_IF, 0);
    emit(OP_LOCAL_GET, 4); emit(OP_LOCAL_GET, 4); emit(OP_MUL, 0); emit(OP_LOCAL_SET, 2);
    int64_t lbl_inner = g_len;
    emit(OP_LOCAL_GET, 2); emit(OP_LOCAL_GET, 0); emit(OP_LT_S, 0); emit(OP_CONST, 0); emit(OP_EQ, 0);
    int64_t br_inner_end = emit(OP_BR_IF, 0);
    emit(OP_LOCAL_GET, 2); emit(OP_CONST, 0); emit(OP_STORE, 0);
    emit(OP_LOCAL_GET, 2); emit(OP_LOCAL_GET, 4); emit(OP_ADD, 0); emit(OP_LOCAL_SET, 2);
    emit(OP_BR, lbl_inner);
    g_args[br_inner_end] = g_len;
    g_args[br_skip_mark] = g_len;
    emit(OP_LOCAL_GET, 4); emit(OP_CONST, 1); emit(OP_ADD, 0); emit(OP_LOCAL_SET, 4);
    emit(OP_BR, lbl_outer);
    g_args[br_outer_end] = g_len;
    emit(OP_CONST, 0); emit(OP_LOCAL_SET, 3);
    emit(OP_CONST, 2); emit(OP_LOCAL_SET, 1);
    int64_t lbl_sum = g_len;
    emit(OP_LOCAL_GET, 1); emit(OP_LOCAL_GET, 0); emit(OP_LT_S, 0); emit(OP_CONST, 0); emit(OP_EQ, 0);
    int64_t br_sum_end = emit(OP_BR_IF, 0);
    emit(OP_LOCAL_GET, 1); emit(OP_LOAD, 0); emit(OP_CONST, 0); emit(OP_EQ, 0);
    int64_t br_not_prime = emit(OP_BR_IF, 0);
    emit(OP_LOCAL_GET, 3); emit(OP_CONST, 31); emit(OP_MUL, 0); emit(OP_LOCAL_GET, 1); emit(OP_ADD, 0);
    emit(OP_CONST, MOD_V); emit(OP_REM_S, 0); emit(OP_LOCAL_SET, 3);
    g_args[br_not_prime] = g_len;
    emit(OP_LOCAL_GET, 1); emit(OP_CONST, 1); emit(OP_ADD, 0); emit(OP_LOCAL_SET, 1);
    emit(OP_BR, lbl_sum);
    g_args[br_sum_end] = g_len;
    emit(OP_LOCAL_GET, 3); emit(OP_RETURN, 0);

    fn_start[1] = g_len;
    emit(OP_LOCAL_GET, 1); emit(OP_CONST, 0); emit(OP_NE, 0);
    int64_t br_rec = emit(OP_BR_IF, 0);
    emit(OP_CONST, 1); emit(OP_RETURN, 0);
    g_args[br_rec] = g_len;
    emit(OP_LOCAL_GET, 0);
    emit(OP_LOCAL_GET, 1); emit(OP_CONST, 1); emit(OP_SHR_S, 0);
    emit(OP_LOCAL_GET, 2);
    emit(OP_CALL, 1);
    emit(OP_LOCAL_TEE, 3);
    emit(OP_LOCAL_GET, 3); emit(OP_MUL, 0); emit(OP_LOCAL_GET, 2); emit(OP_REM_S, 0); emit(OP_LOCAL_SET, 4);
    emit(OP_LOCAL_GET, 1); emit(OP_CONST, 1); emit(OP_AND, 0); emit(OP_CONST, 0); emit(OP_EQ, 0);
    int64_t br_even = emit(OP_BR_IF, 0);
    emit(OP_LOCAL_GET, 4); emit(OP_LOCAL_GET, 0); emit(OP_MUL, 0); emit(OP_LOCAL_GET, 2); emit(OP_REM_S, 0); emit(OP_LOCAL_SET, 4);
    g_args[br_even] = g_len;
    emit(OP_LOCAL_GET, 4); emit(OP_RETURN, 0);

    fn_start[2] = g_len;
    emit(OP_CONST, 0); emit(OP_LOCAL_SET, 3);
    emit(OP_CONST, 0); emit(OP_LOCAL_SET, 2);
    int64_t lbl_drv = g_len;
    emit(OP_LOCAL_GET, 2); emit(OP_LOCAL_GET, 1); emit(OP_LT_S, 0); emit(OP_CONST, 0); emit(OP_EQ, 0);
    int64_t br_drv_end = emit(OP_BR_IF, 0);
    emit(OP_CONST, 512); emit(OP_LOCAL_GET, 2); emit(OP_CONST, 17); emit(OP_MUL, 0); emit(OP_LOCAL_GET, 0); emit(OP_ADD, 0); emit(OP_CONST, 511); emit(OP_AND, 0); emit(OP_ADD, 0);
    emit(OP_CALL, 0);
    emit(OP_LOCAL_SET, 4);
    emit(OP_LOCAL_GET, 4); emit(OP_LOCAL_GET, 2); emit(OP_CONST, 131); emit(OP_MUL, 0); emit(OP_CONST, 7); emit(OP_ADD, 0); emit(OP_XOR, 0);
    emit(OP_CONST, 1000003); emit(OP_REM_S, 0); emit(OP_CONST, 3); emit(OP_ADD, 0);
    emit(OP_CONST, 25); emit(OP_LOCAL_GET, 2); emit(OP_CONST, 31); emit(OP_AND, 0); emit(OP_ADD, 0);
    emit(OP_CONST, MOD_V);
    emit(OP_CALL, 1);
    emit(OP_LOCAL_GET, 4); emit(OP_ADD, 0);
    emit(OP_LOCAL_GET, 3); emit(OP_CONST, 37); emit(OP_MUL, 0); emit(OP_ADD, 0);
    emit(OP_CONST, MOD_V); emit(OP_REM_S, 0); emit(OP_LOCAL_SET, 3);
    emit(OP_LOCAL_GET, 2); emit(OP_CONST, 1); emit(OP_ADD, 0); emit(OP_LOCAL_SET, 2);
    emit(OP_BR, lbl_drv);
    g_args[br_drv_end] = g_len;
    emit(OP_LOCAL_GET, 3); emit(OP_RETURN, 0);

    int64_t stack[1024] = {0};
    int64_t locals_mem[1024] = {0};
    int64_t mem[2048] = {0};
    int64_t frame_pc[128] = {0};
    int64_t frame_base[128] = {0};

    int64_t sp = 0, fp = 0, base = 0;
    locals_mem[0] = 19;
    locals_mem[1] = 140;
    int64_t pc = fn_start[2];
    int64_t steps = 0;
    int64_t result = 0;

    while (1) {
        int64_t op = g_ops[pc];
        int64_t arg = g_args[pc];
        pc += 1;
        steps += 1;
        switch (op) {
            case OP_CONST: stack[sp++] = arg; break;
            case OP_LOCAL_GET: stack[sp++] = locals_mem[base + arg]; break;
            case OP_LOCAL_SET: locals_mem[base + arg] = stack[--sp]; break;
            case OP_LOCAL_TEE: locals_mem[base + arg] = stack[sp - 1]; break;
            case OP_ADD: sp--; stack[sp - 1] += stack[sp]; break;
            case OP_SUB: sp--; stack[sp - 1] -= stack[sp]; break;
            case OP_MUL: sp--; stack[sp - 1] *= stack[sp]; break;
            case OP_DIV_S: sp--; stack[sp - 1] /= stack[sp]; break;
            case OP_REM_S: sp--; stack[sp - 1] %= stack[sp]; break;
            case OP_AND: sp--; stack[sp - 1] &= stack[sp]; break;
            case OP_OR: sp--; stack[sp - 1] |= stack[sp]; break;
            case OP_XOR: sp--; stack[sp - 1] ^= stack[sp]; break;
            case OP_SHL: sp--; stack[sp - 1] <<= (stack[sp] & 63); break;
            case OP_SHR_S: sp--; stack[sp - 1] >>= (stack[sp] & 63); break;
            case OP_LT_S: sp--; stack[sp - 1] = stack[sp - 1] < stack[sp] ? 1 : 0; break;
            case OP_LE_S: sp--; stack[sp - 1] = stack[sp - 1] <= stack[sp] ? 1 : 0; break;
            case OP_EQ: sp--; stack[sp - 1] = stack[sp - 1] == stack[sp] ? 1 : 0; break;
            case OP_NE: sp--; stack[sp - 1] = stack[sp - 1] != stack[sp] ? 1 : 0; break;
            case OP_LOAD: stack[sp - 1] = mem[stack[sp - 1]]; break;
            case OP_STORE: sp -= 2; mem[stack[sp]] = stack[sp + 1]; break;
            case OP_BR: pc = arg; break;
            case OP_BR_IF: sp--; if (stack[sp] != 0) pc = arg; break;
            case OP_CALL: {
                int64_t npar = fn_nparams[arg];
                int64_t nloc = fn_nlocals[arg];
                frame_pc[fp] = pc;
                frame_base[fp] = base;
                fp += 1;
                int64_t new_base = base + 8;
                int64_t k = npar - 1;
                while (k >= 0) { locals_mem[new_base + k] = stack[--sp]; k -= 1; }
                k = npar;
                while (k < nloc) { locals_mem[new_base + k] = 0; k += 1; }
                base = new_base;
                pc = fn_start[arg];
                break;
            }
            case OP_RETURN:
                if (fp == 0) {
                    result = stack[sp - 1];
                    goto done;
                }
                fp -= 1;
                pc = frame_pc[fp];
                base = frame_base[fp];
                break;
        }
    }
done:
    printf("%lld\n%lld\n", (long long)steps, (long long)result);
    return 0;
}
