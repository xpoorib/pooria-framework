# Small explicit dependency container. Bindings are factory functions with no
# arguments; instances are values. No reflection or implicit construction.
use Collections.

type Container { factories as Map[Text, Func], instances as Map[Text, Any] }

function create() as Container
  return Container{factories: {}, instances: {}}.
end

function bind(container as Container, key as Text, factory as Func) as Void
  set container.factories[key] to factory.
  Collections.remove(container.instances, key).
end

function instance(container as Container, key as Text, value as Any) as Void
  set container.instances[key] to value.
  Collections.remove(container.factories, key).
end

function has(container as Container, key as Text) as Bool
  return Collections.has(container.instances, key) or Collections.has(container.factories, key).
end

function resolve(container as Container, key as Text) as Any
  if Collections.has(container.instances, key) then
    return container.instances[key].
  end
  if Collections.has(container.factories, key) then
    return container.factories[key]().
  end
  raise "Container: no binding for '" + key + "'.".
end
