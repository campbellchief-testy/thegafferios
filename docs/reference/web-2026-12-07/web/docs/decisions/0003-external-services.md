# ADR 0003: Defer transactional email and payment providers

## Status

Accepted for Phase 0; payment-provider decision amended 8 November 2026

## Context

Account verification, invitations and password resets will require transactional email. Paid load game credits and chairman entitlements will later require provider-hosted checkout and verified webhooks. Neither provider is needed to prove the Phase 0 runtime and deployment architecture, and selecting one now would create premature operational and commercial coupling.

## Decision

- Defer the transactional email provider until the account-delivery slice.
- Use Stripe-hosted Checkout for commerce, with server-created GBP Checkout Sessions and dynamic payment methods. Stripe credentials remain deployment secrets and are never exposed in the repository or browser configuration.
- Keep public registration and all commerce feature flags disabled until their providers, secrets, delivery/webhook monitoring and failure procedures are configured and tested.
- Use only safe local/array mail and provider stubs during foundation development.
- Do not collect card data directly; the eventual payment integration must use provider-hosted checkout.
- Display the configured price as the total payable. The seller is not currently VAT registered, so receipts and product copy must not describe a VAT amount or issue a VAT invoice.
- Do not offer voluntary refunds after fulfilment, while expressly preserving statutory consumer rights and payment-provider dispute outcomes. Provider refunds and chargebacks still create reversing audit entries.
- Chairman products may be bought repeatedly. Every purchase creates a separate, single-use entitlement for one explicitly selected career; there is no purchase cooldown.

The launch catalogue is version 1 and uses GBP:

| Product | Price | Fulfilment |
|---|---:|---|
| 50 load game credits | £1.49 | 50 career loads |
| 100 load game credits | £2.49 | 100 career loads |
| Unlimited career loads | £19.99 | Permanent account entitlement |
| Local car dealer | £1.49 | £1m career cash injection |
| Lottery winner | £2.49 | £5m career cash injection |
| Fat cat | £9.99 | £100m career cash injection |
| Billionaire | £19.99 | £1bn career cash injection |

## Consequences

Phase 0 may exit without provider credentials. Provider selection remains an explicit gate for enabling registration email delivery or real-money commerce, not an implicit implementation assumption.
