# Stripe deployment guide

The Gaffer uses Stripe-hosted Checkout for one-time GBP purchases. The browser never handles card details and a return redirect never grants credits or chairman entitlements. Fulfilment happens only after a verified Stripe webhook passes the server-owned amount and currency checks.

## Sandbox configuration

1. In the Stripe sandbox, create a restricted API key with the least permissions required to create Checkout Sessions. Do not commit it or expose it through frontend configuration.
2. Create a webhook destination for:
   - `checkout.session.completed`
   - `checkout.session.async_payment_succeeded`
   - `checkout.session.async_payment_failed`
   - `checkout.session.expired`
   - `charge.refunded`
   - `charge.dispute.created`
   - `radar.early_fraud_warning.created`
3. Point the destination to `https://www.thegafferfootballgame.co.uk/game/api/v1/commerce/stripe/webhook` when the application is deployed under `/game`. Use the exact public application base path for other environments.
4. Store the signing secret returned for that destination in the deployment secret store.

Configure these runtime values:

```dotenv
COMMERCE_ENABLED=false
STRIPE_SECRET_KEY=rk_test_...
STRIPE_WEBHOOK_SECRET=whsec_...
STRIPE_INTEGRATION_IDENTIFIER=gafferweb-checkout-qxndpvtr
```

Run the database migrations, clear and rebuild Laravel's configuration cache, then exercise successful, asynchronous, cancelled, expired, refunded and disputed payments in the sandbox. Set `COMMERCE_ENABLED=true` only after those checks pass.

## Production switch

Create separate live restricted-key and webhook secrets. Never reuse sandbox credentials. Confirm the live webhook delivery status and reconciliation records before enabling commerce in production.

Stripe Tax is intentionally disabled because the current product terms state that the seller is not VAT registered. Confirm tax registrations and product tax treatment before enabling automatic tax.

## Billing

The current catalogue contains one-time purchases, so Checkout Sessions use `mode=payment`. If a recurring product is introduced, define its billing interval and cancellation policy first, then add a Stripe Price, subscription-mode Checkout and the Stripe Customer Portal. Do not represent an existing one-time entitlement as a subscription merely to enable Billing.
