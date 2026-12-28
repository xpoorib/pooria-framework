# Password utilities use OpenSSL's EVP_PBE_scrypt through the native host.
# Session persistence is intentionally not claimed by this module.
use "Native".

function hash_password(password as Text) as Text
  return Native.pf_password_hash(password).
end

function verify_password(password as Text, encoded_hash as Text) as Bool
  return Native.pf_password_verify(password, encoded_hash).
end
