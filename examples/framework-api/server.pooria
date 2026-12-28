# Runnable POORIA Framework API using official Web/API and the PooriaDB-backed Store.
# Configure with PF_HOST, PF_PORT, PF_DATABASE, PF_CORS_ORIGIN.
use "../../framework/Config".
use "../../framework/Framework".
use "../../framework/Resources".
use "../../framework/Store".

let config be Config.load().
let application be Framework.create(config).
let store be Store.open(config.database_path).
let items be Store.collection(store, "items").
let item_schema as Map[Text, Any] be {
  "name": Resources.field("text", true, 160),
  "description": Resources.field("text", false, 4000)
}.
Resources.register(application, items, "/api/items", item_schema).
let notes be Store.collection(store, "notes").
let note_schema as Map[Text, Any] be {
  "title": Resources.field("text", true, 160),
  "views": Resources.field("integer", true, 0),
  "score": Resources.field("number", false, 0),
  "published": Resources.field("boolean", false, 0)
}.
Resources.register(application, notes, "/api/notes", note_schema).
Framework.run(application).
