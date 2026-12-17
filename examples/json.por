use "../src/Native".

let value as Map[Text, Any] be Native.pf_json_parse("{\"status\":\"ok\",\"items\":[1,2,3]}").
print(Native.pf_json_stringify(value)).
