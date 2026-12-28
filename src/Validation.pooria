# Deterministic, framework-level validation helpers for common request fields.
use Strings.
use Collections.

function present(value as Any) as Bool
  if value == nil then
    return false.
  end
  if value == "" then
    return false.
  end
  return true.
end

function required_errors(data as Map[Text, Any], names as List[Any]) as Map[Text, Any]
  let errors be {}.
  for item in names do
    let name as Text be item.
    if not Collections.has(data, name) or not present(data[name]) then
      set errors[name] to "This field is required.".
    end
  end
  return errors.
end

function text_length_valid(value as Text, minimum as Int, maximum as Int) as Bool
  let count as Int be Strings.length(value).
  return count >= minimum and count <= maximum.
end

function valid(errors as Map[Text, Any]) as Bool
  return len(errors) == 0.
end

function error_response(errors as Map[Text, Any]) as Map[Text, Any]
  return {"message": "The submitted data is invalid.", "errors": errors}.
end
