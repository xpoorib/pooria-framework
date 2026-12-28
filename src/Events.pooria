# In-process synchronous event dispatcher.
use Collections.

type Dispatcher { listeners as Map[Text, List[Func]] }

function create() as Dispatcher
  return Dispatcher{listeners: {}}.
end

function listen(dispatcher as Dispatcher, event_name as Text, listener as Func) as Void
  if not Collections.has(dispatcher.listeners, event_name) then
    set dispatcher.listeners[event_name] to [].
  end
  Collections.push(dispatcher.listeners[event_name], listener).
end

function dispatch(dispatcher as Dispatcher, event_name as Text, payload as Any) as Void
  if not Collections.has(dispatcher.listeners, event_name) then
    return.
  end
  for listener in dispatcher.listeners[event_name] do
    listener(payload).
  end
end
