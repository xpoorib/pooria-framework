# Plugins

**No plugin ABI or discovery system is implemented.** POORIA 0.1.0 does not expose an FFI/plugin loader. PF modules can import other `.pooria` source files at compile time, but that is not runtime plugin installation, lifecycle hooks, isolation, or compatibility management.