# A small JSON resource controller. All dynamic data is serialized as JSON
# records and stored under framework-owned namespaced keys in DB.
use API.
use Collections.
use Conversion.
use Strings.
use Web.
use "Framework".
use "Store".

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

function validated_document(req as Request) as Map[Any, Any]
  let document as Map[Any, Any] be API.body_object(req).
  let missing as List[Any] be API.missing_fields(document, ["name"]).
  if len(missing) > 0 then
    raise "API: missing required field 'name'".
  end
  let name as Text be "".
  attempt
    set name to Conversion.expect_text(document["name"]).
  rescue problem as Error
    raise "API: field 'name' must be text".
  end
  set name to Strings.trim(name).
  if name == "" or Strings.length(name) > 160 then
    raise "API: field 'name' must contain 1 through 160 characters".
  end
  let description as Text be "".
  if Collections.has(document, "description") and document["description"] != nil then
    attempt
      set description to Conversion.expect_text(document["description"]).
    rescue problem as Error
      raise "API: field 'description' must be text".
    end
  end
  if Strings.length(description) > 2000 then
    raise "API: field 'description' must contain at most 2000 characters".
  end
  return {"name": name, "description": description}.
end

function register(application as Application, store as Store) as Void
  Web.get(application.web, "/health", function(req as Request) as Map[Any, Any]
    return API.ok({"status": "up"}).
  end).

  Web.get(application.web, "/api/items", function(req as Request) as Map[Any, Any]
    return API.ok(Store.list(store)).
  end).

  Web.post(application.web, "/api/items", function(req as Request) as Map[Any, Any]
    let item as Any be Store.create(store, validated_document(req)).
    return API.created(item).
  end).

  Web.get(application.web, "/api/items/:id", function(req as Request) as Map[Any, Any]
    let id as Int be parse_id(req).
    if id < 1 then
      return API.bad_request("id must be a positive integer").
    end
    let item as Any be Store.get(store, id).
    if item == nil then
      return API.not_found("item does not exist").
    end
    return API.ok(item).
  end).

  Web.put(application.web, "/api/items/:id", function(req as Request) as Map[Any, Any]
    let id as Int be parse_id(req).
    if id < 1 then
      return API.bad_request("id must be a positive integer").
    end
    let item as Any be Store.replace(store, id, validated_document(req)).
    if item == nil then
      return API.not_found("item does not exist").
    end
    return API.ok(item).
  end).

  Web.del(application.web, "/api/items/:id", function(req as Request) as Map[Any, Any]
    let id as Int be parse_id(req).
    if id < 1 then
      return API.bad_request("id must be a positive integer").
    end
    if not Store.delete(store, id) then
      return API.not_found("item does not exist").
    end
    return API.no_content().
  end).
end
