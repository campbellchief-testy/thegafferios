# Career-cycle storage checkpoint C1

Run `DEVELOPER_DIR=/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer sh app/apple/test-native-career-cycle.sh` from this checkout.

This is an unconnected storage and migration slice. It adds no game action, network request, target source inclusion, or second-friendly decoder support. Distinct operation records in these tests are synthetic storage fixtures derived from the existing first-friendly report; they do not demonstrate a second playable match.

The active per-career pointer pins only immutable operation, intent, receipt, report, resulting-version and actual acknowledgement identities. Its own revision provides compare-and-swap publication. A durable per-operation plan retains the expected predecessor. Match records are retained by exact operation UUID bytes; weekly records are retained by their source match UUID. Advancing a retained match from due to settled leaves the pointer unchanged. Existing default continuation filenames and budgets remain unchanged: match 256 KiB, weekly 32 MiB; pointer and publication plan use the existing 8 KiB default.

Runtime callers must hold the shared command-admission lock. Lock order remains admission, journal, then retained record. Staging does not publish authority. Witnessing returns after releasing the retained lock; publication then obtains the pointer lock and independently validates its retained source. No lock spans an await. C1 does not wire these APIs into controllers.

Legacy import validates and copies existing records without changing their bytes. A staged legacy record cannot become active without its exact real durable journal acknowledgement. A supplied acknowledgement-shaped value is insufficient. Completed weekly outcomes and their witnesses are copied before the retained match is settled. Corruption fails closed; import never resets or deletes a damaged pointer. Publication and repair do not submit commands or generate operation IDs.

The focused suite uses actual temporary files, two independent publication processes and a subsequent stale-loser attempt. It kills child processes with SIGKILL after stage, after actual journal acknowledgement, after retained witness, immediately before publication, and after publication. Witness and pre-publication are deliberately the same durable boundary; these are process-crash checks, not physical power-loss tests. Existing match, weekly and decision records remain byte-identical. The stage resolver gives any scoped pending command priority and ignores completed financial stages from an older match cycle.

Future host integration must provide fresh snapshots under shared admission, retain receipts before account-journal replacement, and enable the separately reviewed second-friendly intent/receipt contract. These tests make no HTTP, UI, Keychain, device-protection or second-friendly gameplay claim.
