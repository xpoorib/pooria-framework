# Configuration

The current app config lives in `framework/Config.pooria`. It reads environment variables through the pinned POORIA `Files` module and validates values before app startup.

| Variable | Default | Validation / meaning |
|---|---|---|
| `PF_HOST` | `127.0.0.1` | Listen address. Loopback is the safe development default. |
| `PF_PORT` | `0` | Integer 0–65535; zero requests an ephemeral port. |
| `PF_DATABASE` | temp-dir `pooria-framework.db` | Persistent POORIA key/value database path. |
| `PF_MAX_BODY` | `1048576` | Integer from 1024 bytes through 16777216 bytes. |
| `PF_CORS_ORIGIN` | empty (CORS disabled) | `*` or a simple HTTP(S) origin; path/userinfo/control characters are rejected. |

The app exposes typed `Config` values and the `Framework.create` bootstrap consumes them. The validated origin is still a deployment policy choice: wildcard is broad and no credentialed-origin policy is provided.

There is no secrets vault, `.env` loader, secret rotation, or environment-specific profile manager. Do not put credentials in source control or log them. The prior PF environment helpers remain in the compatibility API.
