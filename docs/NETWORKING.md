# Networking capability audit

## Upstream POORIA

At pinned revision `b6845b72c8e83d46e68509623aea11453e0ee3f2`, `src/http.c` is package/registry outbound HTTP infrastructure. It does **not** define general TCP, UDP, DNS, sockets, URL parsing, HTTP request parsing for user programs, or a server. The language has no async network event loop or portable network module in `lib/`.

## PF integration

PF's separate `runtime/pf_native.c` has a POSIX IPv4 TCP listener, bounded HTTP/1.x request parsing and response writing. This is linked into a PF-built runtime through the native registry extension and declared to POORIA in `src/Native.por`. Actual coverage is the TCP integration in `tests/http_integration.py` and `examples/framework-readiness/server.por`.

Limitations: synchronous accept/read/write; one client request per connection; no TLS, UDP, DNS, client sockets, keep-alive, chunked request bodies, multipart parsing, or concurrency; only POSIX is currently supported/tested for PF native code. Limits/timeouts are implementation constants. This is a development proof, not an upstream std.net API or production server.

Any portable upstream networking API requires platform abstractions and CI on Linux/macOS/Windows in `pooria-language`, which cannot be implemented in this framework checkout.