#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <winsock2.h>
#include <ws2tcpip.h>
#else
#include <arpa/inet.h>
#include <netinet/in.h>
#include <signal.h>
#include <sys/socket.h>
#include <unistd.h>
#endif

#include <atomic>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <mutex>
#include <string>
#include <string_view>
#include <thread>
#include <vector>

namespace {

constexpr int CONNS = 16;
constexpr int REQ_PER_CONN = 200;

#ifdef _WIN32
using sock_t = SOCKET;
constexpr sock_t INVALID_SOCK = INVALID_SOCKET;
inline void close_sock(sock_t s) { closesocket(s); }
#else
using sock_t = int;
constexpr sock_t INVALID_SOCK = -1;
inline void close_sock(sock_t s) { ::close(s); }
#endif

bool send_all(sock_t s, const char* data, size_t len) {
    size_t off = 0;
    while (off < len) {
#ifdef _WIN32
        int n = ::send(s, data + off, static_cast<int>(len - off), 0);
#else
        ssize_t n = ::send(s, data + off, len - off, 0);
#endif
        if (n <= 0) return false;
        off += static_cast<size_t>(n);
    }
    return true;
}

uint32_t fnv_update(uint32_t h, std::string_view body) {
    for (unsigned char b : body) {
        h ^= static_cast<uint32_t>(b);
        h *= 16777619u;
    }
    return h;
}

void handle_conn(sock_t conn) {
    char buf[1024];
    std::string acc;
    size_t header_end = std::string::npos;
    while (header_end == std::string::npos) {
#ifdef _WIN32
        int n = ::recv(conn, buf, static_cast<int>(sizeof(buf)), 0);
#else
        ssize_t n = ::recv(conn, buf, sizeof(buf), 0);
#endif
        if (n <= 0) break;
        acc.append(buf, static_cast<size_t>(n));
        header_end = acc.find("\r\n\r\n");
    }
    if (header_end == std::string::npos) {
        close_sock(conn);
        return;
    }
    std::string_view head(acc.data(), header_end);
    size_t sp1 = head.find(' ');
    int seq = 0;
    if (sp1 != std::string_view::npos) {
        size_t p = sp1 + 1;
        while (p < head.size() && head[p] == ' ') ++p;
        size_t sp2 = head.find(' ', p);
        std::string_view path = (sp2 == std::string_view::npos) ? head.substr(p) : head.substr(p, sp2 - p);
        if (path.rfind("/r/", 0) == 0) {
            std::string_view num = path.substr(3);
            for (char ch : num) {
                if (ch >= '0' && ch <= '9') {
                    seq = seq * 10 + (ch - '0');
                } else {
                    break;
                }
            }
        }
    }
    char body[64];
    int blen = std::snprintf(body, sizeof(body), "pong-%d\n", seq);
    char resp[256];
    int rlen = std::snprintf(
        resp, sizeof(resp),
        "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s",
        blen, body);
    (void)send_all(conn, resp, static_cast<size_t>(rlen));
    close_sock(conn);
}

void worker_fn(uint16_t port, int base, uint64_t& out_hash) {
    sockaddr_in addr{};
    addr.sin_family = AF_INET;
    addr.sin_port = htons(port);
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);

    uint32_t h = 2166136261u;
    std::string resp;
    resp.reserve(256);
    char buf[1024];
    char req[128];
    char want[64];

    for (int i = 0; i < REQ_PER_CONN; ++i) {
        int seq = base + i;
        sock_t c = ::socket(AF_INET, SOCK_STREAM, 0);
        if (c == INVALID_SOCK) {
            std::fprintf(stderr, "socket failed\n");
            std::exit(1);
        }
        if (::connect(c, reinterpret_cast<const sockaddr*>(&addr), sizeof(addr)) != 0) {
            std::fprintf(stderr, "connect failed\n");
            close_sock(c);
            std::exit(1);
        }
        int qlen = std::snprintf(
            req, sizeof(req),
            "GET /r/%d HTTP/1.1\r\nHost: 127.0.0.1\r\nConnection: close\r\n\r\n", seq);
        if (!send_all(c, req, static_cast<size_t>(qlen))) {
            std::fprintf(stderr, "write failed\n");
            close_sock(c);
            std::exit(1);
        }
        resp.clear();
        for (;;) {
#ifdef _WIN32
            int n = ::recv(c, buf, static_cast<int>(sizeof(buf)), 0);
#else
            ssize_t n = ::recv(c, buf, sizeof(buf), 0);
#endif
            if (n <= 0) break;
            resp.append(buf, static_cast<size_t>(n));
        }
        close_sock(c);
        size_t idx = resp.find("\r\n\r\n");
        if (idx == std::string::npos) {
            std::fprintf(stderr, "no header end\n");
            std::exit(1);
        }
        std::string_view body(resp.data() + idx + 4, resp.size() - (idx + 4));
        int wlen = std::snprintf(want, sizeof(want), "pong-%d\n", seq);
        if (body != std::string_view(want, static_cast<size_t>(wlen))) {
            std::fprintf(stderr, "body mismatch\n");
            std::exit(1);
        }
        h = fnv_update(h, body);
    }
    out_hash = static_cast<uint64_t>(h);
}

}  // namespace

int main() {
#ifdef _WIN32
    WSADATA wsa{};
    if (WSAStartup(MAKEWORD(2, 2), &wsa) != 0) {
        std::fprintf(stderr, "WSAStartup failed\n");
        return 1;
    }
#else
    ::signal(SIGPIPE, SIG_IGN);
#endif

    sock_t ln = ::socket(AF_INET, SOCK_STREAM, 0);
    if (ln == INVALID_SOCK) {
        std::fprintf(stderr, "listen socket failed\n");
        return 1;
    }
    int yes = 1;
    setsockopt(ln, SOL_SOCKET, SO_REUSEADDR, reinterpret_cast<const char*>(&yes), sizeof(yes));

    sockaddr_in bind_addr{};
    bind_addr.sin_family = AF_INET;
    bind_addr.sin_port = 0;
    bind_addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    if (::bind(ln, reinterpret_cast<const sockaddr*>(&bind_addr), sizeof(bind_addr)) != 0) {
        std::fprintf(stderr, "bind failed\n");
        close_sock(ln);
        return 1;
    }
    socklen_t alen = sizeof(bind_addr);
    if (::getsockname(ln, reinterpret_cast<sockaddr*>(&bind_addr), &alen) != 0) {
        std::fprintf(stderr, "getsockname failed\n");
        close_sock(ln);
        return 1;
    }
    uint16_t port = ntohs(bind_addr.sin_port);
    if (::listen(ln, 1024) != 0) {
        std::fprintf(stderr, "listen failed\n");
        close_sock(ln);
        return 1;
    }

    std::atomic<bool> stop{false};
    std::thread accept_thread([&]() {
        while (!stop.load(std::memory_order_relaxed)) {
            sock_t client = ::accept(ln, nullptr, nullptr);
            if (client == INVALID_SOCK) {
                break;
            }
            std::thread([client]() { handle_conn(client); }).detach();
        }
    });

    std::vector<uint64_t> hashes(CONNS, 0);
    std::vector<std::thread> clients;
    clients.reserve(CONNS);
    for (int w = 0; w < CONNS; ++w) {
        clients.emplace_back([&, w]() { worker_fn(port, w * REQ_PER_CONN, hashes[static_cast<size_t>(w)]); });
    }
    for (auto& th : clients) {
        th.join();
    }

    stop.store(true, std::memory_order_relaxed);
    close_sock(ln);
    // Wake accept_thread if blocked in accept.
    sock_t wake = ::socket(AF_INET, SOCK_STREAM, 0);
    if (wake != INVALID_SOCK) {
        sockaddr_in wake_addr{};
        wake_addr.sin_family = AF_INET;
        wake_addr.sin_port = htons(port);
        wake_addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
        (void)::connect(wake, reinterpret_cast<const sockaddr*>(&wake_addr), sizeof(wake_addr));
        close_sock(wake);
    }
    accept_thread.join();

#ifdef _WIN32
    WSACleanup();
#endif

    uint64_t sum = 0;
    for (uint64_t v : hashes) {
        sum += v;
    }
    std::printf("%d\n%llu\n", CONNS * REQ_PER_CONN, static_cast<unsigned long long>(sum));
    return 0;
}
