# Exact-method router with colon-prefixed parameters, named URL generation and
# an explicit path-prefix grouping helper.
use Strings.
use Collections.
use "Native".

type Route { method as Text, pattern as Text, name as Text, handler as Func }
type Group { routes as List[Any], prefix as Text }

function create() as List[Any]
  return [].
end

function add(routes as List[Any], method as Text, pattern as Text, handler as Func) as List[Any]
  Collections.push(routes, Route{method: Strings.upper(method), pattern: pattern, name: "", handler: handler}).
  return routes.
end

function add_named(routes as List[Any], method as Text, name as Text, pattern as Text, handler as Func) as List[Any]
  Collections.push(routes, Route{method: Strings.upper(method), pattern: pattern, name: name, handler: handler}).
  return routes.
end

function get(routes as List[Any], pattern as Text, handler as Func) as List[Any]
  return add(routes, "GET", pattern, handler).
end

function post(routes as List[Any], pattern as Text, handler as Func) as List[Any]
  return add(routes, "POST", pattern, handler).
end

function put(routes as List[Any], pattern as Text, handler as Func) as List[Any]
  return add(routes, "PUT", pattern, handler).
end

function delete(routes as List[Any], pattern as Text, handler as Func) as List[Any]
  return add(routes, "DELETE", pattern, handler).
end

function named_get(routes as List[Any], name as Text, pattern as Text, handler as Func) as List[Any]
  return add_named(routes, "GET", name, pattern, handler).
end

function group(routes as List[Any], prefix as Text) as Group
  return Group{routes: routes, prefix: prefix}.
end

function join_path(prefix as Text, path as Text) as Text
  if prefix == "" or prefix == "/" then
    return path.
  end
  if path == "" or path == "/" then
    return prefix.
  end
  let prefix_slash as Bool be Strings.ends_with(prefix, "/").
  let path_slash as Bool be Strings.starts_with(path, "/").
  if prefix_slash and path_slash then
    return prefix + Strings.slice(path, 1, Strings.length(path)).
  end
  if prefix_slash or path_slash then
    return prefix + path.
  end
  return prefix + "/" + path.
end

function group_add(grouped as Group, method as Text, path as Text, handler as Func) as List[Any]
  return add(grouped.routes, method, join_path(grouped.prefix, path), handler).
end

function group_get(grouped as Group, path as Text, handler as Func) as List[Any]
  return group_add(grouped, "GET", path, handler).
end

function match(pattern as Text, path as Text) as Any
  let wanted be Strings.split(pattern, "/").
  let actual be Strings.split(path, "/").
  if len(wanted) != len(actual) then
    return nil.
  end
  let params be {}.
  let i as Int be 0.
  while i < len(wanted) do
    let expected as Text be wanted[i].
    let found as Text be Native.pf_path_decode(actual[i]).
    if Strings.starts_with(expected, ":") then
      let name be Strings.slice(expected, 1, Strings.length(expected)).
      set params[name] to found.
    else if expected != found then
      return nil.
    end
    set i to i + 1.
  end
  return params.
end

function dispatch(routes as List[Any], request as Map[Text, Any]) as Any
  let method as Text be request["method"].
  let path as Text be request["path"].
  for item in routes do
    let route as Route be item.
    if route.method == Strings.upper(method) then
      let params be match(route.pattern, path).
      if params != nil then
        return route.handler(request, params).
      end
    end
  end
  return nil.
end

function url_for(routes as List[Any], name as Text, params as Map[Text, Any]) as Text
  for item in routes do
    let route as Route be item.
    if route.name == name then
      let path as Text be route.pattern.
      let segments be Strings.split(path, "/").
      for segment_value in segments do
        let segment as Text be segment_value.
        if Strings.starts_with(segment, ":") then
          let key as Text be Strings.slice(segment, 1, Strings.length(segment)).
          if not Collections.has(params, key) then
            raise "Router.url_for: missing route parameter '" + key + "'.".
          end
          let placeholder as Text be ":" + key.
          let value as Text be Native.pf_url_encode(to_text(params[key])).
          set path to Strings.replace(path, placeholder, value).
        end
      end
      return path.
    end
  end
  raise "Router.url_for: no route named '" + name + "'.".
end

function describe(routes as List[Any]) as List[Any]
  let result be [].
  for item in routes do
    let route as Route be item.
    Collections.push(result, {"method": route.method, "path": route.pattern, "name": route.name}).
  end
  return result.
end
