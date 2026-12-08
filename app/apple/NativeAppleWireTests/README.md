# Controlled signed Apple native wire proof

This standalone Mac executable exercises the production Security signer helper,
Apple session driver/coordinator, private Foundation broker, native Load owner
and real temporary durable journal against the isolated Laravel fixture. The
simulator-only app factory is not selected by this executable.

Run from the iOS checkout with Xcode Beta's explicit `DEVELOPER_DIR`:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 app/tools/test_signed_apple_wire.py \
  --backend /absolute/path/to/isolated/backend-checkout \
  --evidence /absolute/path/to/new/evidence-directory
```

The parent compiles the exact native source, starts the private signed fixture,
receives its key through an inherited anonymous pipe and passes it only in the
native child environment. It never saves or prints keys, codes, cookies or raw
responses. Both processes and the temporary journal are owned by the test and
cleaned up. The evidence records exact source hashes and sanitized results.

The checks cover an active nullable identity, one starting grant of 500 credits,
one-action Load confirmation at 499, free continuation, fresh controller journal
restore, fresh broker session restore, available first friendly and logout.
Final database evidence checks one grant, one career/version and balance 499.

Credentials use an in-memory test store; provider authorization and credential
state are synthetic. This does **not** verify the actual Keychain, simulator
factory/UI, WebKit hydration/Office rendering, real Apple Account, watched match,
process-kill recovery or complete career journey. Those remain separate checks.
