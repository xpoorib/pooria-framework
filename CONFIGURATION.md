# Configuration

There is no layered config-file manager yet. `Native.pf_env(name)` reads an environment variable and returns `nil` when absent. `bin/pooria` provides `PF_ROOT`, `PF_POR`, and newline-delimited `PF_CLI_ARGS` to the POORIA-side CLI. Arguments that contain newlines or are empty cannot be represented by this transport. Example HTTP ports are explicit constants in the example files; use `Http.listen(host, port, routes)` to choose a bind address and port in application code.

Secrets/config vaults, typed config validation, `.env` parsing, and environment-specific configuration are not implemented.