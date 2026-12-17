# Password storage tests use OpenSSL's vetted EVP_PBE_scrypt implementation.
use "../src/Native".
use Strings.

function check(condition as Bool, message as Text) as Void
  if not condition then
    raise "Password test failure: " + message.
  end
end

let first as Text be Native.pf_password_hash("correct horse battery staple").
let second as Text be Native.pf_password_hash("correct horse battery staple").
check(Strings.starts_with(first, "$pf-scrypt$16384$8$1$"), "algorithm and parameter version are explicit").
check(first != second, "random salt differs across hashes").
check(not Strings.contains(first, "correct horse"), "password is not stored in encoding").
check(Native.pf_password_verify("correct horse battery staple", first), "correct password verifies").
check(not Native.pf_password_verify("incorrect", first), "wrong password does not verify").
check(not Native.pf_password_verify("correct horse battery staple", "not-a-password-hash"), "malformed hash fails closed").
print("Password hashing tests passed").
