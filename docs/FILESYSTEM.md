# Filesystem capability audit

The pinned upstream language exposes basic file and directory operations through `lib/Files.pooria` and native functions in upstream `src/natives.c` (`read_file`, `write_file`, `append_file`, `fs_exists`, `fs_remove`, `fs_mkdir`, `fs_is_file`, `fs_is_dir`, `fs_list`). These are actual host operations, but they load/store whole files and do not form a safe file-handle/resource API. There is no dedicated path module with a documented normalization/containment contract, no temp-file abstraction, and no demonstrated cross-platform permission model for a complete FS API.

PF separately adds selected host operations (`pf_mkdir_p`, recursive `pf_remove_tree`, `pf_copy_file`, `pf_absolute`, `pf_env`) in its native bridge. The PF tests currently focus on web/runtime behavior; they are not a comprehensive filesystem driver suite. These calls are not standard-library features of upstream POORIA.

## Security

Do not use string-prefix checks as a path sandbox. Untrusted paths need canonicalized containment and symlink-race handling, neither of which is provided as a general POORIA guarantee. `pf_remove_tree` is destructive: only pass trusted, explicitly scoped paths. No sandbox is claimed.

## Blockers to a complete library

Cross-platform handles/close semantics, path join/normalize semantics, metadata and permissions, atomic replacement, temp files, error taxonomy and leak tests should be added to upstream POORIA with platform CI before PF advertises them as a standard API.