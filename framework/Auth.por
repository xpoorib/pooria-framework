# Password KDF wrappers. This is not a complete authentication/session system.
use "../src/Native".

function hash_password(password as Text) as Text
  return Native.pf_password_hash(password).
end

function verify_password(password as Text, encoded_hash as Text) as Bool
  return Native.pf_password_verify(password, encoded_hash).
end
