use "../src/Response".

let response be Response.with_header(Response.json({"ok": true}), "X-Example: response-helpers").
print("status=" + to_text(response.status)).
print("content-type=" + response.headers[0]).
print(response.body).
