# Database connectivity status

**Blocked / missing.** No connection lifecycle, driver registry, prepared statement binding, result-set model, transaction API or database error type exists in the pinned upstream POORIA runtime or PF modules. SQLite development library availability was not established for this session's current sandbox; prior local check found no `libsqlite3` development package. Python's sqlite module is not used as an application database driver.

The separate `xpoorib/pooria-db` snapshot was inspected at `9e3e5793cf3610a41e6953a5b84272ea053ea0d4`; its tree only has `README.md`, so no API exists to integrate. PF must not define an imaginary adapter and label it compatible.

A proper foundation needs upstream agreed value/handle semantics, driver capability negotiation, explicit close/transaction lifetime, parameterized statements, result iteration, error normalization, supported driver tests, and cancellation/GC rules. User values must never be interpolated into SQL strings. Until then, database and ORM examples are explicitly blocked.