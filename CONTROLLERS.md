# Controllers and resource handlers

POORIA uses functions and records rather than class-based controllers. The current framework pattern is a schema-driven resource registration:

```pooria
let collection be Store.collection(store, "items").
let schema as Map[Text, Any] be {
  "name": Resources.field("text", true, 160),
  "active": Resources.field("boolean", false, 0)
}.
Resources.register(application, collection, "/api/items", schema).
```

`framework/Resources.pooria` registers list/create/read/replace/delete handlers using POORIA `Web` routes and `API` envelopes. Use custom `Web.get/post/...` function handlers for behavior that does not fit simple CRUD. There is no reflection-based action discovery, controller base class, or generator. The previous `Router`-style handlers remain documented in the compatibility examples only.
