# Context-specific output encoding. This does not sanitize JavaScript, CSS,
# URLs, SQL, or arbitrary HTML fragments.
use Strings.

function escape_html(value as Text) as Text
  let escaped as Text be Strings.replace(value, "&", "&amp;").
  set escaped to Strings.replace(escaped, "<", "&lt;").
  set escaped to Strings.replace(escaped, ">", "&gt;").
  set escaped to Strings.replace(escaped, "\"", "&quot;").
  set escaped to Strings.replace(escaped, "'", "&#39;").
  return escaped.
end

function safe_header_value(value as Text) as Bool
  return not Strings.contains(value, "\r") and not Strings.contains(value, "\n").
end
