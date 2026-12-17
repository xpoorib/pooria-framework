use "../src/Container".
use "../src/Events".

function make_label() as Text
  return "resolved from factory".
end

function report(payload as Any) as Void
  print("event payload: " + to_text(payload)).
end

let container be Container.create().
Container.bind(container, "label", make_label).
print(Container.resolve(container, "label")).
let events be Events.create().
Events.listen(events, "ready", report).
Events.dispatch(events, "ready", "framework core").
