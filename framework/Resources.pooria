# Schema-driven JSON CRUD route registration over framework collections.
# A schema is Map[Text, Any] whose descriptors are returned by field().
use API.
use Binary.
use Collections.
use Conversion.
use JSON.
use Strings.
use Web.
use "Framework".
use "Store".

function field(kind as Text, required as Bool, max_length as Int) as Map[Any, Any]
  if kind != "text" and kind != "integer" and kind != "number" and kind != "boolean" then
    raise "PF API: field kind must be text, integer, number, or boolean".
  end
  if max_length < 0 or max_length > 1048576 then
    raise "PF API: field max_length must be between 0 and 1048576".
  end
  if kind != "text" and max_length != 0 then
    raise "PF API: max_length applies to text fields only".
  end
  return {"kind": kind, "required": required, "max_length": max_length}.
end

function validate_path(path as Text) as Void
  if Strings.length(path) < 2 or not Strings.starts_with(path, "/") or Strings.ends_with(path, "/") then
    raise "PF API: resource path must be an absolute non-root path without a trailing slash".
  end
  if Strings.contains(path, "?") or Strings.contains(path, "#") or Strings.contains(path, "..") then
    raise "PF API: resource path cannot contain query, fragment, or parent path syntax".
  end
end

function validate_document(req as Request, schema as Map[Text, Any]) as Map[Any, Any]
  let input as Map[Any, Any] be API.body_object(req).
  let output as Map[Any, Any] be {}.
  # Reject extra keys rather than silently persisting typos or client-controlled IDs.
  for input_key in Collections.keys(input) do
    let key as Text be Conversion.expect_text(input_key).
    if not Collections.has(schema, key) then
      raise "PF VALIDATION: unknown field '" + key + "'".
    end
  end
  for schema_key in Collections.keys(schema) do
    let name as Text be Conversion.expect_text(schema_key).
    let spec as Map[Any, Any] be Conversion.expect_map(schema[name]).
    let kind as Text be Conversion.expect_text(spec["kind"]).
    let required as Bool be Conversion.expect_bool(spec["required"]).
    let max_length as Int be Conversion.expect_int(spec["max_length"]).
    let present as Bool be Collections.has(input, name) and input[name] != nil.
    if required and not present then
      raise "PF VALIDATION: missing required field '" + name + "'".
    end
    if present then
      let value as Any be input[name].
      if kind == "text" then
        let text_value as Text be "".
        attempt
          set text_value to Conversion.expect_text(value).
        rescue problem as Error
          raise "PF VALIDATION: field '" + name + "' must be text".
        end
        if required and Strings.trim(text_value) == "" then
          raise "PF VALIDATION: field '" + name + "' cannot be empty".
        end
        if max_length > 0 and Strings.length(text_value) > max_length then
          raise "PF VALIDATION: field '" + name + "' exceeds its maximum length".
        end
        set output[name] to text_value.
      else if kind == "integer" then
        let number as Int be 0.
        attempt
          set number to Conversion.expect_int(value).
        rescue problem as Error
          raise "PF VALIDATION: field '" + name + "' must be an integer".
        end
        set output[name] to number.
      else if kind == "number" then
        if type_of(value) != "Int" and type_of(value) != "Num" then
          raise "PF VALIDATION: field '" + name + "' must be a number".
        end
        set output[name] to value.
      else
        let flag as Bool be false.
        attempt
          set flag to Conversion.expect_bool(value).
        rescue problem as Error
          raise "PF VALIDATION: field '" + name + "' must be a boolean".
        end
        set output[name] to flag.
      end
    end
  end
  if len(Binary.str_bytes(JSON.stringify(output))) > 3400 then
    raise "PF VALIDATION: encoded record exceeds the framework's 3400-byte document limit".
  end
  return output.
end

function parse_id(req as Request) as Int
  let raw as Text be API.path_param(req, "id").
  let id as Int be 0.
  let valid as Bool be false.
  attempt
    set id to to_int(raw).
    set valid to true.
  rescue problem as Error
    set valid to false.
  end
  if not valid or id < 1 then
    return 0.
  end
  return id.
end

function register(application as Application, collection as Collection, path as Text, schema as Map[Text, Any]) as Void
  validate_path(path).
  if len(schema) == 0 then
    raise "PF API: a resource schema must define at least one field".
  end
  for key in Collections.keys(schema) do
    let name as Text be Conversion.expect_text(key).
    let spec as Map[Any, Any] be Conversion.expect_map(schema[name]).
    let kind as Text be Conversion.expect_text(spec["kind"]).
    let required as Bool be Conversion.expect_bool(spec["required"]).
    let max_length as Int be Conversion.expect_int(spec["max_length"]).
    if name == "" or name == "id" or kind == "" then
      raise "PF API: invalid or reserved schema field".
    end
    if kind != "text" and kind != "integer" and kind != "number" and kind != "boolean" then
      raise "PF API: unsupported type in schema for '" + name + "'".
    end
    if max_length < 0 or max_length > 1048576 or (kind != "text" and max_length != 0) then
      raise "PF API: invalid max_length in schema for '" + name + "'".
    end
  end

  Web.get(application.web, path, function(req as Request) as Map[Any, Any]
    return API.ok(Store.list(collection)).
  end).

  Web.post(application.web, path, function(req as Request) as Map[Any, Any]
    let values as Map[Any, Any] be validate_document(req, schema).
    return API.created(Store.create(collection, values)).
  end).

  Web.get(application.web, path + "/:id", function(req as Request) as Map[Any, Any]
    let id as Int be parse_id(req).
    if id < 1 then
      return API.bad_request("id must be a positive integer").
    end
    let item as Any be Store.get(collection, id).
    if item == nil then
      return API.not_found("resource does not exist").
    end
    return API.ok(item).
  end).

  Web.put(application.web, path + "/:id", function(req as Request) as Map[Any, Any]
    let id as Int be parse_id(req).
    if id < 1 then
      return API.bad_request("id must be a positive integer").
    end
    let values as Map[Any, Any] be validate_document(req, schema).
    let item as Any be Store.replace(collection, id, values).
    if item == nil then
      return API.not_found("resource does not exist").
    end
    return API.ok(item).
  end).

  Web.del(application.web, path + "/:id", function(req as Request) as Map[Any, Any]
    let id as Int be parse_id(req).
    if id < 1 then
      return API.bad_request("id must be a positive integer").
    end
    if not Store.delete(collection, id) then
      return API.not_found("resource does not exist").
    end
    return API.no_content().
  end).
end
