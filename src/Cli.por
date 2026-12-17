# POORIA-side command registry. bin/pooria is a small argument/environment
# launcher; command selection and reporting live here in POORIA.
use "Native".
use Collections.
use IO.

function help(args as List[Text]) as Int
  print("POORIA Framework command line").
  print("Usage: pooria COMMAND [arguments]").
  print("Commands: build, check FILE, run FILE, serve FILE, test, doctor, help").
  print("This release intentionally exposes no unimplemented generators or DB commands.").
  return 0.
end

function execute(command as List[Text]) as Int
  let result as Map[Text, Any] be Native.pf_exec(command).
  let output as Text be result["stdout"].
  if output != "" then
    print(output).
  end
  return result["code"].
end

function root_path() as Text
  let root be Native.pf_env("PF_ROOT").
  if root == nil then
    return ".".
  end
  return root.
end

function por_path() as Text
  let por be Native.pf_env("PF_POR").
  if por == nil then
    return "por".
  end
  return por.
end

function build(args as List[Text]) as Int
  return execute(["bash", root_path() + "/tools/build.sh"]).
end

function check(args as List[Text]) as Int
  if len(args) < 2 then
    print("pooria check: expected a .por source file").
    return 2.
  end
  return execute([por_path(), "check", args[1]]).
end

function run(args as List[Text]) as Int
  if len(args) < 2 then
    print("pooria run: expected a .por source file").
    return 2.
  end
  return execute([por_path(), "run", args[1]]).
end

function serve(args as List[Text]) as Int
  return run(args).
end

function test(args as List[Text]) as Int
  return execute(["bash", root_path() + "/tests/run.sh"]).
end

function doctor(args as List[Text]) as Int
  print("POORIA Framework checkout: " + root_path()).
  print("Checking pinned POORIA toolchain...").
  return execute([por_path(), "version"]).
end

let arguments as List[Text] be Native.pf_args().
let commands as Map[Text, Func] be {
  "help": help,
  "build": build,
  "check": check,
  "run": run,
  "serve": serve,
  "test": test,
  "doctor": doctor
}.
if len(arguments) == 0 then
  help(arguments).
else
  let command as Text be arguments[0].
  if not Collections.has(commands, command) then
    print("pooria: unknown command '" + command + "'. Run 'pooria help'.").
    IO.exit(2).
  end
  let status as Int be commands[command](arguments).
  if status != 0 then
    IO.exit(status).
  end
end
