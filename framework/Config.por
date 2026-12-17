# Typed runtime configuration for the POORIA Framework. Defaults bind only
# to loopback; public exposure must be an explicit deployment decision.
use Files.
use Strings.

type Config { host as Text, port as Int, database_path as Text, max_body as Int, cors_origin as Text }

function env_integer(name as Text, fallback as Int, minimum as Int, maximum as Int) as Int
  let raw as Text be Files.env_or(name, to_text(fallback)).
  let parsed as Int be fallback.
  let valid as Bool be false.
  attempt
    set parsed to to_int(raw).
    set valid to true.
  rescue problem as Error
    set valid to false.
  end
  if not valid or parsed < minimum or parsed > maximum then
    raise "PF configuration: " + name + " must be an integer from " + to_text(minimum) + " through " + to_text(maximum).
  end
  return parsed.
end

function origin_valid(origin as Text) as Bool
  if origin == "" or origin == "*" then
    return true.
  end
  let start as Int be 0.
  if Strings.starts_with(origin, "https://") then
    set start to 8.
  else if Strings.starts_with(origin, "http://") then
    set start to 7.
  else
    return false.
  end
  if Strings.length(origin) <= start then
    return false.
  end
  let i as Int be start.
  while i < Strings.length(origin) do
    let code as Int be Strings.ord(Strings.slice(origin, i, i + 1)).
    let alpha as Bool be (code >= 65 and code <= 90) or (code >= 97 and code <= 122).
    let digit as Bool be code >= 48 and code <= 57.
    if not alpha and not digit and code != 45 and code != 46 and code != 58 and code != 91 and code != 93 then
      return false.
    end
    set i to i + 1.
  end
  return true.
end

function load() as Config
  let host as Text be Files.env_or("PF_HOST", "127.0.0.1").
  let database_path as Text be Files.env_or("PF_DATABASE", Files.join(Files.temp_dir(), "pooria-framework.pdb")).
  let origin as Text be Files.env_or("PF_CORS_ORIGIN", "").
  if not origin_valid(origin) then
    raise "PF configuration: PF_CORS_ORIGIN must be *, or an HTTP(S) origin without path, credentials, or control characters".
  end
  return Config{host: host, port: env_integer("PF_PORT", 0, 0, 65535), database_path: database_path, max_body: env_integer("PF_MAX_BODY", 1048576, 1024, 16777216), cors_origin: origin}.
end
