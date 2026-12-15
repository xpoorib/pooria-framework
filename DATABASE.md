# Database

**Not implemented.** PF currently has no database connection API, adapter interface, functional drivers, connection pool, SQL builder, prepared statement layer, transaction support, or migration runner. The upstream language source examined for this project did not expose a database runtime binding.

The separate public repository `xpoorib/pooria-db` was inspected at commit `9e3e5793cf3610a41e6953a5b84272ea053ea0d4` (2026-12-15). That revision contains only a two-line README and no implementation/API to integrate. No driver or API is invented here. Do not infer database support from the project skeleton or from CLI command names in the original planning prompt.

Revisit integration only after the database project provides source, a documented interface, and a working tested implementation.