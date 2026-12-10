# Local backend frontend tests 069

Independent, disposable-store runtime coverage for the schema-2 cap25 squad and transfer actions. The suite calls the real `LocalBackendFrontendController` and native authority; it does not use PHP expected worlds, live profiles, Keychain, migrations, WKWebView, or device state.

Run only the bounded suite:

```sh
app/apple/LocalBackendFrontendTests069/test-native-backend-squad-transfers.sh
```

It covers strict request admission, a real opening offer reject and separate accept, list/withdraw, shortlist add/remove, main/reserve round trips, exact public economy/football refreshes, revision/account/calendar invariants, read-only resume, stale/foreign no-write fences, and uncertain persistence followed by explicit Finish.
