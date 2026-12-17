# Runnable POORIA Framework JSON API over the official Web/API/DB stack.
# Configure with PF_HOST, PF_PORT, PF_DATABASE, PF_CORS_ORIGIN.
use "../../framework/Config".
use "../../framework/Framework".
use "../../framework/Resources".
use "../../framework/Store".

let config be Config.load().
let application be Framework.create(config).
let store be Store.open(config.database_path).
Resources.register(application, store).
Framework.run(application).
