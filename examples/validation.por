use "../src/Validation".
use "../src/Native".

let submitted be {"name": "", "email": "dev@example.invalid"}.
let errors be Validation.required_errors(submitted, ["name", "email"]).
if Validation.valid(errors) then
  print("valid").
else
  print(Native.pf_json_stringify(Validation.error_response(errors))).
end
