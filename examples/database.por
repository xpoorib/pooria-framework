# Run with: ./bin/por-pf run examples/database.por
use "../src/Database".
use "../src/Migrations".
use "../src/QueryBuilder".
use "../src/Auth".

let database be Database.connect(":memory:").
let migrations as List[Any] be [
  {"name": "001_users", "up": "CREATE TABLE users (id INTEGER PRIMARY KEY, email TEXT NOT NULL UNIQUE, password_hash TEXT NOT NULL)", "down": "DROP TABLE users"}
].
Migrations.migrate(database, migrations).
let password_hash be Auth.hash_password("change-this-example-password").
QueryBuilder.insert(database, "users", {"email": "ada@example.invalid", "password_hash": password_hash}).
let user_query be QueryBuilder.where(QueryBuilder.select("users"), "email", "=", "ada@example.invalid").
let user as Map[Text, Any] be QueryBuilder.first(database, user_query).
print("User found: " + to_text(user["email"])).
print("Password verified: " + to_text(Auth.verify_password("change-this-example-password", user["password_hash"]))).
Database.close(database).
