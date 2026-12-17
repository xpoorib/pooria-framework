# End-to-end test client for the separately running ecosystem API service.
use Collections.
use Conversion.
use Files.
use "../framework/EcosystemAPI".

function require(condition as Bool, message as Text) as Void
  if not condition then
    raise "ecosystem API client test: " + message.
  end
end

let base as Text be Files.env_or("PF_ECOSYSTEM_API_BASE", "").
let client be EcosystemAPI.connect(base).

let health as Map[Any, Any] be EcosystemAPI.health(client).
require(health["ok"] == true and health["status"] == 200, "health uses real HTTP and decodes the success envelope").
let health_data as Map[Any, Any] be Conversion.expect_map(health["data"]).
require(health_data["status"] == "up", "health payload is returned as data").

let version as Map[Any, Any] be EcosystemAPI.version(client).
require(version["ok"] == true and version["status"] == 200, "version response succeeds").
let version_data as Map[Any, Any] be Conversion.expect_map(version["data"]).
require(version_data["api"] == "1", "version endpoint contract is compatible").

let saved as Map[Any, Any] be EcosystemAPI.save_program(client, "PF integration", "print(42).\n").
require(saved["ok"] == true and saved["status"] == 201, "program create returns 201").
let saved_data as Map[Any, Any] be Conversion.expect_map(saved["data"]).
let id as Int be to_int(to_text(saved_data["id"])).
require(id > 0 and saved_data["name"] == "PF integration", "created record is decoded").

let listed as Map[Any, Any] be EcosystemAPI.list_programs(client).
require(listed["ok"] == true and type_of(listed["data"]) == "List", "program list decodes as a list").
let listed_data as List[Any] be Conversion.expect_list(listed["data"]).
require(len(listed_data) == 1, "list reflects created record").

let fetched as Map[Any, Any] be EcosystemAPI.get_program(client, id).
require(fetched["ok"] == true and fetched["data"]["id"] == id, "program detail endpoint works").

let updated as Map[Any, Any] be EcosystemAPI.update_program(client, id, {"name": "PF integration updated"}).
require(updated["ok"] == true and updated["data"]["name"] == "PF integration updated", "program update works").

let missing as Map[Any, Any] be EcosystemAPI.get_program(client, 999999).
require(missing["ok"] == false and missing["status"] == 404, "API failures retain HTTP status").
let missing_error as Map[Any, Any] be Conversion.expect_map(missing["error"]).
require(missing_error["code"] == "not_found", "structured ecosystem error is preserved").

let disabled as Map[Any, Any] be EcosystemAPI.check_source(client, "print(1).\n").
require(disabled["ok"] == false and disabled["status"] == 501, "501 error response is decoded").
let disabled_error as Map[Any, Any] be Conversion.expect_map(disabled["error"]).
require(disabled_error["code"] == "unsupported", "unsupported error code is preserved").

let removed as Map[Any, Any] be EcosystemAPI.delete_program(client, id).
require(removed["ok"] == true and removed["status"] == 204, "empty 204 delete is accepted").
print("POORIA Framework ecosystem API client integration passed").
