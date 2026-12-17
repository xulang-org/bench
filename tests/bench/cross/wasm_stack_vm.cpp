#include <array>
#include <cstdint>
#include <cstdio>

namespace {

constexpr int64_t MOD_V = 1000000007LL;

enum Op : int64_t {
    OP_CONST = 0, OP_LOCAL_GET = 1, OP_LOCAL_SET = 2, OP_LOCAL_TEE = 3,
    OP_ADD = 4, OP_SUB = 5, OP_MUL = 6, OP_DIV_S = 7, OP_REM_S = 8,
    OP_AND = 9, OP_OR = 10, OP_XOR = 11, OP_SHL = 12, OP_SHR_S = 13,
    OP_LT_S = 14, OP_LE_S = 15, OP_EQ = 16, OP_NE = 17,
    OP_LOAD = 18, OP_STORE = 19, OP_BR = 20, OP_BR_IF = 21,
    OP_CALL = 22, OP_RETURN = 23
};

struct Program {
    std::array<int64_t, 512> ops{};
    std::array<int64_t, 512> args{};
    int64_t len = 0;

    int64_t emit(int64_t op, int64_t arg) {
        int64_t idx = len;
        ops[static_cast<size_t>(idx)] = op;
        args[static_cast<size_t>(idx)] = arg;
        len += 1;
        return idx;
    }
};

}  // namespace

int main() {
    Program prog;
    std::array<int64_t, 3> fn_start = {0, 0, 0};
    constexpr std::array<int64_t, 3> fn_nparams = {1, 3, 2};
    constexpr std::array<int64_t, 3> fn_nlocals = {5, 5, 5};

    fn_start[0] = prog.len;
    prog.emit(OP_CONST, 0); prog.emit(OP_LOCAL_SET, 1);
    int64_t lbl_init = prog.len;
    prog.emit(OP_LOCAL_GET, 1); prog.emit(OP_LOCAL_GET, 0); prog.emit(OP_LT_S, 0); prog.emit(OP_CONST, 0); prog.emit(OP_EQ, 0);
    int64_t br_init_end = prog.emit(OP_BR_IF, 0);
    prog.emit(OP_LOCAL_GET, 1); prog.emit(OP_CONST, 1); prog.emit(OP_STORE, 0);
    prog.emit(OP_LOCAL_GET, 1); prog.emit(OP_CONST, 1); prog.emit(OP_ADD, 0); prog.emit(OP_LOCAL_SET, 1);
    prog.emit(OP_BR, lbl_init);
    prog.args[static_cast<size_t>(br_init_end)] = prog.len;
    prog.emit(OP_CONST, 0); prog.emit(OP_CONST, 0); prog.emit(OP_STORE, 0);
    prog.emit(OP_CONST, 1); prog.emit(OP_CONST, 0); prog.emit(OP_STORE, 0);
    prog.emit(OP_CONST, 2); prog.emit(OP_LOCAL_SET, 4);
    int64_t lbl_outer = prog.len;
    prog.emit(OP_LOCAL_GET, 4); prog.emit(OP_LOCAL_GET, 4); prog.emit(OP_MUL, 0); prog.emit(OP_LOCAL_GET, 0); prog.emit(OP_LT_S, 0); prog.emit(OP_CONST, 0); prog.emit(OP_EQ, 0);
    int64_t br_outer_end = prog.emit(OP_BR_IF, 0);
    prog.emit(OP_LOCAL_GET, 4); prog.emit(OP_LOAD, 0); prog.emit(OP_CONST, 0); prog.emit(OP_EQ, 0);
    int64_t br_skip_mark = prog.emit(OP_BR_IF, 0);
    prog.emit(OP_LOCAL_GET, 4); prog.emit(OP_LOCAL_GET, 4); prog.emit(OP_MUL, 0); prog.emit(OP_LOCAL_SET, 2);
    int64_t lbl_inner = prog.len;
    prog.emit(OP_LOCAL_GET, 2); prog.emit(OP_LOCAL_GET, 0); prog.emit(OP_LT_S, 0); prog.emit(OP_CONST, 0); prog.emit(OP_EQ, 0);
    int64_t br_inner_end = prog.emit(OP_BR_IF, 0);
    prog.emit(OP_LOCAL_GET, 2); prog.emit(OP_CONST, 0); prog.emit(OP_STORE, 0);
    prog.emit(OP_LOCAL_GET, 2); prog.emit(OP_LOCAL_GET, 4); prog.emit(OP_ADD, 0); prog.emit(OP_LOCAL_SET, 2);
    prog.emit(OP_BR, lbl_inner);
    prog.args[static_cast<size_t>(br_inner_end)] = prog.len;
    prog.args[static_cast<size_t>(br_skip_mark)] = prog.len;
    prog.emit(OP_LOCAL_GET, 4); prog.emit(OP_CONST, 1); prog.emit(OP_ADD, 0); prog.emit(OP_LOCAL_SET, 4);
    prog.emit(OP_BR, lbl_outer);
    prog.args[static_cast<size_t>(br_outer_end)] = prog.len;
    prog.emit(OP_CONST, 0); prog.emit(OP_LOCAL_SET, 3);
    prog.emit(OP_CONST, 2); prog.emit(OP_LOCAL_SET, 1);
    int64_t lbl_sum = prog.len;
    prog.emit(OP_LOCAL_GET, 1); prog.emit(OP_LOCAL_GET, 0); prog.emit(OP_LT_S, 0); prog.emit(OP_CONST, 0); prog.emit(OP_EQ, 0);
    int64_t br_sum_end = prog.emit(OP_BR_IF, 0);
    prog.emit(OP_LOCAL_GET, 1); prog.emit(OP_LOAD, 0); prog.emit(OP_CONST, 0); prog.emit(OP_EQ, 0);
    int64_t br_not_prime = prog.emit(OP_BR_IF, 0);
    prog.emit(OP_LOCAL_GET, 3); prog.emit(OP_CONST, 31); prog.emit(OP_MUL, 0); prog.emit(OP_LOCAL_GET, 1); prog.emit(OP_ADD, 0);
    prog.emit(OP_CONST, MOD_V); prog.emit(OP_REM_S, 0); prog.emit(OP_LOCAL_SET, 3);
    prog.args[static_cast<size_t>(br_not_prime)] = prog.len;
    prog.emit(OP_LOCAL_GET, 1); prog.emit(OP_CONST, 1); prog.emit(OP_ADD, 0); prog.emit(OP_LOCAL_SET, 1);
    prog.emit(OP_BR, lbl_sum);
    prog.args[static_cast<size_t>(br_sum_end)] = prog.len;
    prog.emit(OP_LOCAL_GET, 3); prog.emit(OP_RETURN, 0);

    fn_start[1] = prog.len;
    prog.emit(OP_LOCAL_GET, 1); prog.emit(OP_CONST, 0); prog.emit(OP_NE, 0);
    int64_t br_rec = prog.emit(OP_BR_IF, 0);
    prog.emit(OP_CONST, 1); prog.emit(OP_RETURN, 0);
    prog.args[static_cast<size_t>(br_rec)] = prog.len;
    prog.emit(OP_LOCAL_GET, 0);
    prog.emit(OP_LOCAL_GET, 1); prog.emit(OP_CONST, 1); prog.emit(OP_SHR_S, 0);
    prog.emit(OP_LOCAL_GET, 2);
    prog.emit(OP_CALL, 1);
    prog.emit(OP_LOCAL_TEE, 3);
    prog.emit(OP_LOCAL_GET, 3); prog.emit(OP_MUL, 0); prog.emit(OP_LOCAL_GET, 2); prog.emit(OP_REM_S, 0); prog.emit(OP_LOCAL_SET, 4);
    prog.emit(OP_LOCAL_GET, 1); prog.emit(OP_CONST, 1); prog.emit(OP_AND, 0); prog.emit(OP_CONST, 0); prog.emit(OP_EQ, 0);
    int64_t br_even = prog.emit(OP_BR_IF, 0);
    prog.emit(OP_LOCAL_GET, 4); prog.emit(OP_LOCAL_GET, 0); prog.emit(OP_MUL, 0); prog.emit(OP_LOCAL_GET, 2); prog.emit(OP_REM_S, 0); prog.emit(OP_LOCAL_SET, 4);
    prog.args[static_cast<size_t>(br_even)] = prog.len;
    prog.emit(OP_LOCAL_GET, 4); prog.emit(OP_RETURN, 0);

    fn_start[2] = prog.len;
    prog.emit(OP_CONST, 0); prog.emit(OP_LOCAL_SET, 3);
    prog.emit(OP_CONST, 0); prog.emit(OP_LOCAL_SET, 2);
    int64_t lbl_drv = prog.len;
    prog.emit(OP_LOCAL_GET, 2); prog.emit(OP_LOCAL_GET, 1); prog.emit(OP_LT_S, 0); prog.emit(OP_CONST, 0); prog.emit(OP_EQ, 0);
    int64_t br_drv_end = prog.emit(OP_BR_IF, 0);
    prog.emit(OP_CONST, 512); prog.emit(OP_LOCAL_GET, 2); prog.emit(OP_CONST, 17); prog.emit(OP_MUL, 0); prog.emit(OP_LOCAL_GET, 0); prog.emit(OP_ADD, 0); prog.emit(OP_CONST, 511); prog.emit(OP_AND, 0); prog.emit(OP_ADD, 0);
    prog.emit(OP_CALL, 0);
    prog.emit(OP_LOCAL_SET, 4);
    prog.emit(OP_LOCAL_GET, 4); prog.emit(OP_LOCAL_GET, 2); prog.emit(OP_CONST, 131); prog.emit(OP_MUL, 0); prog.emit(OP_CONST, 7); prog.emit(OP_ADD, 0); prog.emit(OP_XOR, 0);
    prog.emit(OP_CONST, 1000003); prog.emit(OP_REM_S, 0); prog.emit(OP_CONST, 3); prog.emit(OP_ADD, 0);
    prog.emit(OP_CONST, 25); prog.emit(OP_LOCAL_GET, 2); prog.emit(OP_CONST, 31); prog.emit(OP_AND, 0); prog.emit(OP_ADD, 0);
    prog.emit(OP_CONST, MOD_V);
    prog.emit(OP_CALL, 1);
    prog.emit(OP_LOCAL_GET, 4); prog.emit(OP_ADD, 0);
    prog.emit(OP_LOCAL_GET, 3); prog.emit(OP_CONST, 37); prog.emit(OP_MUL, 0); prog.emit(OP_ADD, 0);
    prog.emit(OP_CONST, MOD_V); prog.emit(OP_REM_S, 0); prog.emit(OP_LOCAL_SET, 3);
    prog.emit(OP_LOCAL_GET, 2); prog.emit(OP_CONST, 1); prog.emit(OP_ADD, 0); prog.emit(OP_LOCAL_SET, 2);
    prog.emit(OP_BR, lbl_drv);
    prog.args[static_cast<size_t>(br_drv_end)] = prog.len;
    prog.emit(OP_LOCAL_GET, 3); prog.emit(OP_RETURN, 0);

    std::array<int64_t, 1024> stack{};
    std::array<int64_t, 1024> locals_mem{};
    std::array<int64_t, 2048> mem{};
    std::array<int64_t, 128> frame_pc{};
    std::array<int64_t, 128> frame_base{};

    size_t sp = 0;
    size_t fp = 0;
    int64_t base = 0;
    locals_mem[0] = 19;
    locals_mem[1] = 140;
    int64_t pc = fn_start[2];
    int64_t steps = 0;
    int64_t result = 0;
    bool running = true;

    while (running) {
        int64_t op = prog.ops[static_cast<size_t>(pc)];
        int64_t arg = prog.args[static_cast<size_t>(pc)];
        pc += 1;
        steps += 1;
        switch (op) {
            case OP_CONST: stack[sp++] = arg; break;
            case OP_LOCAL_GET: stack[sp++] = locals_mem[static_cast<size_t>(base + arg)]; break;
            case OP_LOCAL_SET: locals_mem[static_cast<size_t>(base + arg)] = stack[--sp]; break;
            case OP_LOCAL_TEE: locals_mem[static_cast<size_t>(base + arg)] = stack[sp - 1]; break;
            case OP_ADD: --sp; stack[sp - 1] += stack[sp]; break;
            case OP_SUB: --sp; stack[sp - 1] -= stack[sp]; break;
            case OP_MUL: --sp; stack[sp - 1] *= stack[sp]; break;
            case OP_DIV_S: --sp; stack[sp - 1] /= stack[sp]; break;
            case OP_REM_S: --sp; stack[sp - 1] %= stack[sp]; break;
            case OP_AND: --sp; stack[sp - 1] &= stack[sp]; break;
            case OP_OR: --sp; stack[sp - 1] |= stack[sp]; break;
            case OP_XOR: --sp; stack[sp - 1] ^= stack[sp]; break;
            case OP_SHL: --sp; stack[sp - 1] <<= (stack[sp] & 63); break;
            case OP_SHR_S: --sp; stack[sp - 1] >>= (stack[sp] & 63); break;
            case OP_LT_S: --sp; stack[sp - 1] = stack[sp - 1] < stack[sp] ? 1 : 0; break;
            case OP_LE_S: --sp; stack[sp - 1] = stack[sp - 1] <= stack[sp] ? 1 : 0; break;
            case OP_EQ: --sp; stack[sp - 1] = stack[sp - 1] == stack[sp] ? 1 : 0; break;
            case OP_NE: --sp; stack[sp - 1] = stack[sp - 1] != stack[sp] ? 1 : 0; break;
            case OP_LOAD: stack[sp - 1] = mem[static_cast<size_t>(stack[sp - 1])]; break;
            case OP_STORE: sp -= 2; mem[static_cast<size_t>(stack[sp])] = stack[sp + 1]; break;
            case OP_BR: pc = arg; break;
            case OP_BR_IF: --sp; if (stack[sp] != 0) pc = arg; break;
            case OP_CALL: {
                auto uarg = static_cast<size_t>(arg);
                int64_t npar = fn_nparams[uarg];
                int64_t nloc = fn_nlocals[uarg];
                frame_pc[fp] = pc;
                frame_base[fp] = base;
                fp += 1;
                int64_t new_base = base + 8;
                for (int64_t k = npar - 1; k >= 0; --k) {
                    locals_mem[static_cast<size_t>(new_base + k)] = stack[--sp];
                }
                for (int64_t k = npar; k < nloc; ++k) {
                    locals_mem[static_cast<size_t>(new_base + k)] = 0;
                }
                base = new_base;
                pc = fn_start[uarg];
                break;
            }
            case OP_RETURN:
                if (fp == 0) {
                    result = stack[sp - 1];
                    running = false;
                } else {
                    fp -= 1;
                    pc = frame_pc[fp];
                    base = frame_base[fp];
                }
                break;
            default:
                break;
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(steps),
                static_cast<long long>(result));
    return 0;
}
