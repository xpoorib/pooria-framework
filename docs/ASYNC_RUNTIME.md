# Async and concurrency audit

The pinned POORIA VM executes bytecode synchronously on one VM stack. No future/promise/task value, event loop, scheduler, cancellation protocol, non-blocking I/O integration, or VM thread-safety guarantee exists in the language revision examined. PF's request server is likewise synchronous.

No async keyword or facade is added: without resumable VM frames or safe task ownership, such syntax would not provide real asynchronous semantics. Until an upstream design is implemented and tested, embed one VM per process/thread only when its runtime ownership is isolated and do not share a VM across threads. PF's global callback context in `src/Middleware.pooria` assumes single-threaded request dispatch.

A language-level async proposal must specify task state transitions, await suspension/resumption, error and cancellation propagation, resource cleanup, shutdown behavior, and GC roots before adding syntax. It must first land in `pooria-language`; this branch cannot modify that repository.