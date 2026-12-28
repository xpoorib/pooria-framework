use "../src/Database".
use "../src/QueryBuilder".

function check(condition as Bool, message as Text) as Void
  if not condition then
    raise "QueryBuilder test failure: " + message.
  end
end

let db be Database.connect(":memory:").
Database.execute(db, "CREATE TABLE people (id INTEGER PRIMARY KEY, name TEXT, age INTEGER)", []).
QueryBuilder.insert(db, "people", {"name": "Ada", "age": 36}).
QueryBuilder.insert(db, "people", {"name": "Grace", "age": 40}).
QueryBuilder.insert(db, "people", {"name": "Linus", "age": 18}).

let selected be QueryBuilder.select("people").
QueryBuilder.where(selected, "age", ">=", 30).
QueryBuilder.order_by(selected, "name", "ASC").
let result be QueryBuilder.all(db, selected).
check(len(result) == 2, "filters and ordering").
let first_result as Map[Text, Any] be result[0].
let second_result as Map[Text, Any] be result[1].
check(first_result["name"] == "Ada" and second_result["name"] == "Grace", "ordered results").

let by_name be QueryBuilder.select("people").
QueryBuilder.where(by_name, "name", "=", "Ada' OR 1=1 --").
check(len(QueryBuilder.all(db, by_name)) == 0, "data remains parameterized").
let page be QueryBuilder.select("people").
QueryBuilder.order_by(page, "id", "ASC").
QueryBuilder.limit(page, 1).
QueryBuilder.offset(page, 1).
let page_row as Map[Text, Any] be QueryBuilder.first(db, page).
check(page_row["name"] == "Grace", "limit and offset").

QueryBuilder.update(db, "people", {"age": 37}, QueryBuilder.where(QueryBuilder.select("people"), "name", "=", "Ada")).
let updated_row as Map[Text, Any] be Database.fetch_one(db, "SELECT age FROM people WHERE name = ?", ["Ada"]).
check(updated_row["age"] == 37, "parameterized update").
QueryBuilder.delete(db, "people", QueryBuilder.where(QueryBuilder.select("people"), "name", "=", "Linus")).
check(len(Database.query(db, "SELECT id FROM people", [])) == 2, "parameterized delete").

let malicious_rejected as Bool be false.
attempt
  QueryBuilder.select("people; DROP TABLE people").
rescue problem as Error
  set malicious_rejected to true.
end
check(malicious_rejected, "identifier injection rejected").
let bad_operator_rejected as Bool be false.
attempt
  QueryBuilder.where(QueryBuilder.select("people"), "age", "= 1 OR 1=1 --", 1).
rescue problem as Error
  set bad_operator_rejected to true.
end
check(bad_operator_rejected, "operator injection rejected").
let forged_query as Query be Query{table: "people", columns: ["*"], conditions: [Condition{column: "age) OR 1=1 --", operator: "=", connector: "AND"}], orders: [], values: [18], limit: 0, offset: 0, has_limit: false}.
let forged_rejected as Bool be false.
attempt
  QueryBuilder.all(db, forged_query).
rescue problem as Error
  set forged_rejected to true.
end
check(forged_rejected, "public query record cannot bypass identifier validation").
Database.close(db).
print("Query builder tests passed").
