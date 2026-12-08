> **DEC-014 CURRENT ARCHITECTURE:** the complete game is being ported to local Swift. PHP is a parity oracle only; gameplay/save/load/credit APIs and the hybrid setup/assessment below are historical, not the selected production engine. See [local architecture](docs/contracts/local-swift-game-engine.md) and the revised local backlog. Existing reference coverage/business rules remain in force; old hybrid evidence is not local-engine completion.

# The Gaffer Web native macOS and iOS packaging migration plan

**Current product override DEC-013:** native Sign in with Apple only; new server-verified app accounts activate automatically with500 load-game credits once in the account-creation ledger transaction. Native password/approval/invitation/reset/reviewer-approval wording below is superseded for the app; existing web policy is unchanged. Existing accounts/balances are not reset or migrated implicitly. See [current Apple account contract](docs/delivery/apple-sign-in-contract.md). Historical device/session lists and alternatives remain proposals until scoped implementation proves them.


**Document status:** Strategy assessment with current game-parity specification pack  
**Original assessment date:** 30 November 2026  
**Game specification refresh:** 7 December 2026  
**Source assessed:** `/Users/lukecampbell/GitHub/thegafferweb`  
**Primary targets:** macOS, iPhone, and iPad  
**Related assessment:** `codename-one-java-conversion-plan.md` (mentioned by the original assessment; not present in this checkout)  
**No application conversion or packaging is authorised by this document.**

## Current development baseline — 7 December 2026

The Apple product is now specified as the **complete game with close parity to the current web version**, including its green terminal management screens and Retro Bowl style pixel-football highlight feel. The current documentation package is:

- [Specification index and complete source documents](docs/README.md).
- [Full Apple game specification](docs/The_Gaffer_iOS_Game_Spec.md): gameplay, complete screen coverage, career/world/economy rules, current flow and source precedence.
- [Visual and highlight specification](docs/The_Gaffer_iOS_Visual_and_Highlight_Spec.md): exact current palette and component references, sprites, stadiums, kits, goal/penalty cutaways, timing, sound and responsive/device gates.
- [Updated delivery slices and acceptance plan](docs/The_Gaffer_iOS_Delivery_Plan.md): maps the full current game onto phases N0–N9 below.
- [Agentic development team and working agreement](docs/The_Gaffer_Agentic_Development_Team.md): four roles, shared records, independent QA gates, isolation, reporting and the prepared first assignment. Delivery-manager planning has started; app implementation has not.
- [Delivery-manager backlog and assignments](docs/delivery/README.md): requirement traceability, milestones, testable acceptance criteria, developer/QA work packages and first-journey plan.
- [Complete copied web product specification](docs/reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) and [complete current user manual](docs/reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md).

The captured source is the local `thegafferweb` working tree, branch `feature/retro-match-engine`, HEAD `3b755533297da1ef0e521a8fcea5e05cf6e9a49c`, with a clean recorded working tree in the [snapshot manifest](docs/reference/web-2026-12-07/manifest.json). Earlier pre-capture revision labels were reconciled during backlog QA without replacing the reference files. This is not a claim about production deployment. Exact CSS, frontend presentation code, football domain/services, world data and API contracts are captured as implementation reference.

**Scope and precedence:** the linked current game and visual specifications supersede conflicting historical assumptions below. In particular, iPhone is a full player client; the current green palette replaces the old draft palette; Retro sprites are the default; current longer goal/penalty timing replaces the blanket two-second statement; routine Full Text and Instant Result use the compact full-time flow; current live changes retain batch/replay semantics. The current world includes European competitions and the Euro Super League. This update does not select a new offline/account-free architecture or authorize application conversion, deployment or purchases.

**Planning status:** source capture and specification reconciliation are complete. All packaging spikes, implementation, runtime/device checks, store validation and release work remain outstanding. Sections 1–25 preserve the original strategy and phase analysis; framework comparisons, estimates, repository size figures and policy guidance retain their original assessment date unless specifically amended. They must be checked before an implementation decision.

## 1. Purpose

This document compares realistic ways to ship The Gaffer Web as a macOS and iOS application, recommends a migration route, and breaks that route into phases and independently deliverable slices. It now sits beside the complete copied web references and the current Apple game, visual and delivery specifications linked above. Those current specifications resolve conflicts with the historical source documents.

The migration must preserve the current product's most valuable property: one authoritative server owns careers, match outcomes, saves, credits, purchases, and account state. Native packaging changes the client and release channels. It must not create a second source of truth.

## 2. Executive recommendation

There is no zero-cost “package website as native” switch. Every viable route must address:

- phone-scale product design, not just CSS shrinking;
- native authentication and secure credential storage;
- iOS/macOS lifecycle, process death, resume, windowing and deep links;
- App Store digital-goods rules for save credits and chairman entitlements;
- local caching and unknown network outcomes;
- match renderer performance, audio and interruption behavior;
- accessibility through VoiceOver and full macOS keyboard control;
- signing, notarization, App Store review, crash diagnostics and version compatibility.

### Recommended route

Use a **two-stage, reuse-first migration**:

1. Refactor the existing React application into a portable player client with a typed API boundary, token/device authentication, responsive phone/tablet/desktop layouts, lifecycle-safe match playback, and platform-service interfaces.
2. Run two short packaging spikes:
   - **Tauri 2 for both macOS and iOS**, because it can package the existing Vite/React frontend for both Apple platforms from one shell;
   - **Capacitor for iOS plus Tauri for macOS**, because Capacitor's core focus is iOS/Android/web and it provides a mature web-first iOS bridge, while Tauri is a credible desktop wrapper.
3. Choose the single Tauri shell only if its iOS plugin, lifecycle, accessibility, purchase and match-performance evidence is as strong as the split-shell route. Otherwise accept two thin native shells around one React product.
4. Keep Laravel, MariaDB, the web administration client, Stripe web commerce, and all authoritative simulation on the server.
5. If the product goal changes from “reuse and ship” to “best possible Apple application,” choose a SwiftUI multiplatform rewrite instead. Do not drift into it accidentally halfway through a wrapper project.

### Strategic ranking for this codebase

| Rank | Strategy | Best use | Verdict |
|---:|---|---|---|
| 1 | Portable React + Tauri 2 spike; Capacitor/Tauri fallback | Fastest credible App Store/Mac route with maximum reuse | Recommended discovery path |
| 2 | PWA / Safari web apps | Lowest cost, validate mobile demand, no store requirement | Ship first regardless |
| 3 | SwiftUI multiplatform | Highest Apple-native quality and longest Apple-specific life | Premium rewrite option |
| 4 | Flutter | Strong shared custom UI across iOS/macOS/Android | Good if accepting Dart/UI rewrite |
| 5 | Kotlin + Compose Multiplatform | Shared iOS/desktop/Android UI and Kotlin ecosystem | Good if Kotlin is preferred; still a rewrite |
| 6 | React Native + React Native macOS | React mental model and native views | Less source reuse than the name implies; macOS is out-of-tree |
| 7 | Codename One | Java is a hard organisational constraint | Feasible, but not the best reuse route |
| 8 | Electron macOS + separate iOS shell | Very mature desktop web packaging | Acceptable Mac fallback; heavy and not a unified Apple strategy |

The ranking is specific to the inspected React/Laravel codebase. It is not a universal framework ranking.

## 3. Current-system facts that drive the decision

### 3.1 Size and shape — original assessment figures

These counts are historical and were not recalculated by the game-specification refresh. The versioned source snapshot is the current parity reference.

The inspected product contains approximately:

- 21,800 lines of PHP application code;
- 32,000 lines of TypeScript/TSX/CSS client code;
- 104 backend test files plus frontend unit and Playwright tests;
- a roughly 11,700-line `PlayerGame.tsx` and 4,100-line `PlayerGame.css`;
- a roughly 1,770-line `MatchViewer.tsx` and 800-line match stylesheet;
- a Laravel server responsible for authentication, authorization, simulation, snapshots, credits, commerce, administration and operational health.

The current frontend is not merely a set of static pages. It contains hash routing, cookie/CSRF handling, window prompts/alerts, `localStorage`, `sessionStorage`, pointer/keyboard interaction, browser audio synthesis, timers, `requestAnimationFrame`, document visibility handling, payment redirects, and match recovery. A wrapper can run much of this code, but it cannot make all of those behaviors correct on iOS and macOS without changes.

### 3.2 Updated Apple product scope

The older web specification deferred native apps and treated phone matchday as secondary. The 7 December specification refresh supersedes that scope: iPhone, iPad and Mac must support the complete player career, including management and watched matches. Portrait management and usable portrait matches are required, with landscape available for more pitch space. The interface must closely match the current web game rather than receive a new native art direction.

Use the [current feature matrix](docs/The_Gaffer_iOS_Game_Spec.md) and [visual acceptance contract](docs/The_Gaffer_iOS_Visual_and_Highlight_Spec.md) for implementation. Choose packaging through the existing real-device spike, now including actual retro sprites, stadium, goals and penalty cutaways. Keep the authoritative server architecture unless a separate product decision changes it.

### 3.3 Trust boundary

All strategies in this document retain:

```text
App/PWA client
    -> versioned HTTPS API
        -> Laravel authoritative application
            -> MariaDB, snapshots, credit ledger, receipt ledger
```

The client may cache read models, lineup drafts, preferences and presentation progress. It does not resolve matches, grant credits, redeem entitlements, or overwrite career state without an authoritative versioned server command.

## 4. Strategy A — progressive web app and Safari web apps

### 4.1 Description

Make the existing application a high-quality installable web app. On current Apple platforms, users can add a site to the iPhone/iPad Home Screen and add a site to the Mac Dock. Apple WebKit documents standalone Home Screen behavior and Web Push for installed web apps. This route does not create an App Store binary. See [Web Push for iOS/iPadOS web apps](https://webkit.org/blog/13878/web-push-for-web-apps-on-ios-and-ipados/) and [Safari 26 web-app behavior](https://webkit.org/blog/17333/webkit-features-in-safari-26-0/).

### 4.2 Reuse

Very high. React, TypeScript, CSS, API calls, tests and deployment remain. Most work improves the actual product and transfers to later wrapper strategies.

### 4.3 Advantages

- fastest and cheapest route;
- one deployed version, immediate rollback;
- no App Store review, signing or native release train;
- current same-origin authentication and Stripe flow can remain;
- validates whether phone users actually want the product;
- every responsive/accessibility improvement benefits all users;
- forms the reusable frontend for Capacitor, Tauri or Electron.

### 4.4 Costs and limits

- discovery/installability is weaker than an App Store listing;
- iOS background behavior and storage remain browser-governed;
- no native store purchase integration;
- some OS integrations and support diagnostics are weaker;
- the match renderer still runs in WebKit;
- users may perceive it as a website even when installed;
- a PWA does not satisfy an explicit “native app” requirement.

### 4.5 Verdict

Build this foundation even if a native binary is approved. Skipping it means placing a desktop-oriented web app inside a native shell and calling the result mobile.

## 5. Strategy B — Capacitor on iOS, Tauri on macOS

### 5.1 Description

Use the existing Vite/React production build in two thin shells:

- Capacitor iOS hosts it in `WKWebView` and exposes Swift/Objective-C plugins;
- Tauri macOS hosts the static frontend in the system webview and exposes a constrained Rust/native command surface.

Capacitor officially describes itself as a web-focused native runtime that can be dropped into an existing JavaScript project. Its official application targets are Android, iOS and web, so it is not the macOS solution here. See [Capacitor overview](https://capacitorjs.com/docs), [iOS guide](https://capacitorjs.com/docs/ios), and [environment setup](https://capacitorjs.com/docs/getting-started/environment-setup/).

Tauri describes its frontend as static HTML/CSS/JavaScript/Wasm served in a webview and recommends Vite for SPA frontends. It documents both macOS and iOS App Store distribution. See [frontend configuration](https://v2.tauri.app/start/frontend/) and [App Store distribution](https://v2.tauri.app/distribute/app-store/).

### 5.2 Reuse

High for product UI and tests. Native service adapters, authentication, purchases, lifecycle, secure storage, deep links, crash reporting and release automation are new. Some CSS and interaction behavior must be device-specific.

### 5.3 Advantages

- least risky web-first iOS route among the wrapper choices;
- direct reuse of React/TypeScript/Vite;
- normal Xcode project and ability to add Swift plugins;
- Tauri produces a relatively lean Mac wrapper using the system webview;
- each platform shell can specialize without contaminating product logic;
- backend remains unchanged apart from native API/auth/commerce needs.

### 5.4 Costs and limits

- two shell technologies, plugin APIs and release pipelines;
- TypeScript application code is shared, but secure storage/purchases/deep links have two adapter implementations;
- CSS/WebKit behavior still defines most UI;
- Mac App Store sandbox and iOS lifecycle must be tested independently;
- any Capacitor community plugin is a dependency risk and must be audited;
- Tauri adds Rust knowledge and a security boundary that the team must understand;
- wrapper success can encourage endless patching of a UI that should have been redesigned.

### 5.5 Verdict

This is the **fallback recommendation** if the unified Tauri 2 spike is not convincing on iOS. Operationally messier than one shell, but it separates a mature iOS-webview route from a strong lightweight Mac route.

## 6. Strategy C — Tauri 2 for both iOS and macOS

### 6.1 Description

Use one Tauri project, the current React/Vite frontend, shared Rust commands where appropriate, and Apple-specific native code/plugins only where necessary. Tauri's official distribution guide covers both iOS and macOS and uses Xcode for the Apple build/archive path.

### 6.2 Reuse

High. The frontend can remain React/TypeScript. A meaningful amount of shell and plugin logic can be shared, but platform capabilities still diverge.

### 6.3 Advantages

- one packaging framework for both targets;
- small desktop footprint compared with bundling Chromium;
- Rust command layer can implement tightly controlled secure/native operations;
- same Vite output and application-service abstractions;
- direct Mac and iOS App Store paths are documented.

### 6.4 Costs and limits

- mobile support is newer than Tauri's desktop heritage;
- plugin availability and behavior must be proven for secure credentials, purchases, links, notifications, audio and lifecycle;
- Rust becomes a production language and hiring/support requirement;
- the app is still primarily a web UI;
- webview differences and mobile memory constraints remain;
- App Store acceptance is not guaranteed merely because packaging is supported.

### 6.5 Verdict

This is the **preferred spike** because it offers the cleanest reuse story. It becomes the production recommendation only after a real-device vertical slice passes all gates. Do not select it from documentation alone.

## 7. Strategy D — Electron on macOS plus a separate iOS route

### 7.1 Description

Use Electron for Mac and Capacitor, Tauri, or a native client for iOS. Electron packages the app and a Chromium/Node runtime into a desktop executable. Its official documentation covers packaging, code signing and store distribution. See [Electron distribution overview](https://www.electronjs.org/docs/latest/tutorial/distribution-overview).

### 7.2 Advantages

- mature ecosystem and large hiring pool;
- excellent compatibility with the existing React/browser application;
- Chromium consistency rather than system WebKit differences;
- rich desktop integrations and mature updater/packaging tooling.

### 7.3 Costs and limits

- no iOS target, so this is never a unified solution;
- large binary and memory footprint for an information-dense game;
- larger dependency/security surface;
- Mac App Store sandboxing and Node capabilities require care;
- high overhead relative to what this product needs.

### 7.4 Verdict

Keep as a macOS fallback if Tauri blocks a required feature. It is technically safe but strategically inelegant for a Mac+iOS programme.

## 8. Strategy E — SwiftUI multiplatform or UIKit + Mac Catalyst

### 8.1 Description

Write a new Apple client in Swift. Two main shapes are possible:

- SwiftUI multiplatform target sharing iOS/iPadOS/macOS application and view code with platform branches;
- iPad-first UIKit application brought to macOS with Mac Catalyst.

Apple documents that iOS, iPadOS and macOS apps can share a SwiftUI multiplatform target, while Mac Catalyst brings an iPad app to macOS from the same project/source. See [configuring a multiplatform app](https://developer.apple.com/documentation/xcode/configuring-a-multiplatform-app-target) and [Mac Catalyst](https://developer.apple.com/documentation/uikit/mac-catalyst).

### 8.2 Reuse

Low for UI code. OpenAPI contracts, JSON fixtures, visual design, product copy and server behavior are reusable. Pure TypeScript presentation helpers need a Swift port. The Laravel backend remains.

### 8.3 Advantages

- best access to Apple platform capabilities, accessibility, input, windows, menus, StoreKit and diagnostics;
- no cross-platform framework lag between Apple SDK release and application access;
- strongest chance of a first-class Mac app rather than a web/mobile window;
- large Apple developer ecosystem and first-party documentation;
- StoreKit and universal-purchase designs fit naturally.

### 8.4 Costs and limits

- near-total client rewrite;
- iOS and macOS still need different navigation and information layouts;
- SwiftUI framework behavior changes across OS releases and requires version-specific testing;
- no Android reuse;
- a UIKit/Catalyst-first route can still feel like an iPad app on Mac unless explicitly optimized;
- two clients (web and Apple) remain indefinitely.

### 8.5 Verdict

Choose this if “native” means premium Apple behavior and the business accepts the cost. Do not choose it merely to get an App Store icon. For Apple-only targets and long product life, it is the most strategically robust rewrite.

## 9. Strategy F — Flutter

### 9.1 Description

Rewrite the client in Dart/Flutter for iOS and macOS, optionally Android and web. Flutter officially supports iOS and macOS and supports integrating modules into existing native apps. See [Flutter FAQ](https://docs.flutter.dev/resources/faq), [supported platforms](https://docs.flutter.dev/reference/supported-platforms), and [add-to-app](https://docs.flutter.dev/add-to-app).

### 9.2 Reuse

Low for React/DOM/CSS. Product behavior, assets, fixtures, OpenAPI and backend remain. Presentation helpers are ported to Dart. The match viewer can be rebuilt with Flutter's custom painting/animation stack.

### 9.3 Advantages

- one mature custom-rendered UI across mobile and desktop;
- strong tooling, performance profiling and package ecosystem;
- good fit for a visually bespoke retro interface;
- Android becomes a straightforward additional target;
- easier shared UI than separate Swift/Kotlin clients.

### 9.4 Costs and limits

- full UI rewrite in a new language;
- custom-drawn controls require deliberate platform behavior and accessibility work;
- desktop polish is not automatic;
- plugin/platform-channel risk for store and native services;
- framework/runtime footprint and upgrade cadence;
- current official support is phasing out Intel Mac in later macOS generations, which must be reconciled with the product's Mac support policy.

### 9.5 Verdict

A strong alternative if the project accepts a rewrite and wants Android too. Prefer over Codename One when Java is not a constraint and the hiring/ecosystem advantage matters.

## 10. Strategy G — Kotlin and Compose Multiplatform

### 10.1 Description

Rewrite the client in Kotlin using Kotlin Multiplatform and Compose Multiplatform for iOS and desktop/macOS, optionally Android. JetBrains currently classifies Kotlin Multiplatform core and Compose Multiplatform UI as stable for iOS and desktop. See [supported platforms](https://kotlinlang.org/docs/multiplatform/supported-platforms.html) and [FAQ](https://kotlinlang.org/docs/multiplatform/faq.html).

### 10.2 Reuse

Low for the existing React UI. Backend remains PHP. Contracts and fixtures remain reusable; UI helpers are ported. Kotlin models can be shared across iOS, desktop and later Android.

### 10.3 Advantages

- modern typed language and declarative UI;
- strong shared UI/business-logic story across iOS, Android and desktop;
- access to platform-specific APIs where required;
- large JVM/Kotlin talent pool compared with Codename One;
- good fit for a custom retro UI and deterministic client state machines.

### 10.4 Costs and limits

- full UI rewrite and Gradle/Kotlin Native/Xcode build complexity;
- multiplatform library compatibility needs continuous management;
- desktop packaging and macOS idioms still require dedicated work;
- shared canvas-rendered controls do not become native controls automatically;
- current Compose compatibility documentation should be checked for minimum iOS/macOS and architecture requirements at project start.

### 10.5 Verdict

The best JVM-family alternative if the team wants a broader ecosystem than Codename One and accepts Kotlin rather than Java. It is not a packaging shortcut.

## 11. Strategy H — React Native plus React Native macOS

### 11.1 Description

Rewrite views using React Native components while preserving some TypeScript, state and pure helper code. iOS is a primary React Native target. macOS is an out-of-tree partner platform, not the core platform. React Native's own documentation lists React Native macOS under out-of-tree platforms. See [React Native out-of-tree platforms](https://reactnative.dev/docs/out-of-tree-platforms).

### 11.2 Reuse

Medium for TypeScript types, helper functions and React concepts; low for TSX markup tied to DOM elements and almost none for CSS. Browser APIs and the current match viewer must be replaced.

### 11.3 Advantages

- team keeps TypeScript and React mental models;
- native component model on iOS;
- large mobile ecosystem and hiring pool;
- possible reuse of application state and validation helpers after extraction.

### 11.4 Costs and limits

- “React” does not mean current React DOM code compiles;
- macOS support has a separate release/support surface;
- native modules and New Architecture compatibility require discipline;
- custom match rendering likely needs an additional graphics library/native work;
- desktop-specific controls and dense tables may need substantial custom implementation.

### 11.5 Verdict

Reasonable if Android/iOS become more important than Mac and the team strongly prefers TypeScript. Weaker than Flutter/Kotlin/SwiftUI for a macOS-first quality bar, and weaker than wrappers for source reuse.

## 12. Strategy I — Codename One Java

The original assessment refers to `codename-one-java-conversion-plan.md`, which is not present in this checkout. In summary: Codename One is feasible, but it rewrites the React UI and does not justify rewriting Laravel. Choose it only when Java is a hard organisational constraint and the Phase 1 native build/match/accessibility/commerce spikes pass.

## 13. Comparative decision matrix

Scores are 1 (poor) to 5 (strong). “Reuse” means reuse of this actual React codebase, not generic cross-platform reuse.

| Strategy | Current-code reuse | iOS maturity | Mac quality ceiling | One shared client | Native API/store fit | Team/ecosystem | Delivery risk |
|---|---:|---:|---:|---:|---:|---:|---:|
| PWA | 5 | 3 | 3 | 5 | 1 | 5 | 5 |
| Capacitor iOS + Tauri Mac | 5 | 4 | 4 | 3 | 4 | 4 | 4 |
| Tauri 2 both | 5 | 3 | 4 | 5 | 3 | 3 | 3 |
| Electron Mac + Capacitor iOS | 5 | 4 | 4 | 2 | 4 | 5 | 4 |
| SwiftUI multiplatform | 1 | 5 | 5 | 4 | 5 | 5 | 2 |
| Flutter | 1 | 5 | 4 | 5 | 4 | 5 | 3 |
| Kotlin/Compose | 1 | 4 | 4 | 5 | 4 | 4 | 3 |
| React Native + macOS | 2 | 5 | 3 | 4 | 4 | 5 | 3 |
| Codename One | 1 | 4 | 3 | 5 | 3 | 2 | 2 |

### 13.1 Decision rule

- If **time-to-market and reuse** dominate: PWA, then wrapper spike.
- If **one wrapper technology** dominates: prove Tauri 2 on iOS; do not assume.
- If **lowest iOS wrapper risk** dominates: Capacitor iOS + Tauri macOS.
- If **best Apple product** dominates: SwiftUI.
- If **iOS + Android + desktop custom UI** dominates and rewrite is acceptable: Flutter or Kotlin/Compose.
- If **Java is mandatory**: Codename One, retaining Laravel.
- If **Mac only must ship quickly**: Tauri or Electron; do not let that choose the iOS architecture by accident.

## 14. Recommended target architecture

### 14.1 Frontend layers

Refactor toward these boundaries before adding shells:

```text
src/
  contracts/              generated API types only
  core/                   pure TypeScript state, projections, validation
  services/
    api/                  typed server gateway
    auth/                 session interface
    purchases/            store-neutral interface
    secureStorage/        interface, no browser assumptions
    lifecycle/            visibility/resume/termination abstraction
    navigation/           typed route model
    telemetry/            redacted diagnostics interface
  features/               career, squad, match, market, club, account
  platform/
    web/
    capacitor-ios/
    tauri/
  ui/
    phone/
    tablet/
    desktop/
```

This is a conceptual boundary; exact folders should follow the source repository's conventions. The important rule is that feature logic never calls `window`, `document`, cookies, local storage, Capacitor, Tauri or StoreKit directly.

### 14.2 Backend boundary

Retain Laravel and add:

- device/token sessions beside current web cookie sessions;
- concrete OpenAPI response schemas;
- explicit idempotency and result lookup for native mutations;
- client compatibility/minimum-version responses;
- account deletion/export;
- store-neutral receipt and entitlement ledger;
- native deep-link endpoints;
- support telemetry keyed by request ID and app version.

### 14.3 Shell responsibilities

The native shell owns only:

- secure credentials;
- app lifecycle and deep/universal links;
- store purchases and receipt handoff;
- push/local notifications if added;
- external browser and share sheets;
- native menus, windows, dock behavior and updates on Mac;
- crash/native diagnostic bridging;
- file access only where a product feature requires it.

It does not resolve matches, mutate saves, calculate balances, or duplicate server validation.

## 15. Specification integration

The companion specifications now live in the selected `thegafferios` repository. The full web source documents and implementation reference are frozen under a dated directory; the web repository is not modified by this planning update.

```text
docs/
  README.md
  The_Gaffer_iOS_Game_Spec.md
  The_Gaffer_iOS_Visual_and_Highlight_Spec.md
  The_Gaffer_iOS_Delivery_Plan.md
  reference/web-2026-12-07/
    README.md
    manifest.json
    working-tree.patch
    recent-commits.txt
    web/docs/                     # complete imported product spec and manual
    web/frontend/src/             # exact styling and presentation reference
    web/backend/app/              # football domain and career services
    web/contracts/openapi.json
    docs/match/
    docs/euro/
```

Platform authority, chosen shell, authentication, store commerce and Mac distribution decisions should be recorded with evidence when their delivery gates are reached. The current snapshot is a specification reference, not an Apple build tree.

### 15.1 Product-spec additions

The Apple client specification must define:

- complete client versus companion positioning;
- iPhone portrait/landscape match promise;
- iPad and Mac layout behaviors;
- minimum OS and architecture support;
- offline promise;
- accessibility and reduced-motion behavior;
- registration/account deletion flow;
- purchase model and cross-platform entitlements;
- notification policy;
- privacy/telemetry policy;
- web/native feature parity and deliberate differences;
- web-player support lifetime.

### 15.2 Implementation-plan notation

Use the existing repository's slice discipline:

- `[ ]` not started;
- `[~]` in progress;
- `[x]` complete with evidence;
- `[!]` blocked with recorded reason.

Every slice must leave the web application deployable and must include its contract, security, accessibility, lifecycle, operational and rollback effects.

## 16. Phased migration plan

### Phase N0 — product decision and baselines

**7 December update:** full-player Apple scope, complete source references and documented behavior/visual baselines are now in the specification pack. Device support, measured performance budgets and shell selection still need delivery evidence. Use P0–P2 in the linked delivery plan to close these gates.

#### Entry gate

- access to source, staging, Apple developer accounts and representative devices;
- agreement that no server authority moves into the client.

#### Slice N0.1 — define product position

- [ ] Decide full client versus companion.
- [ ] Define iPhone match behavior in portrait and landscape.
- [ ] Confirm iPad scope.
- [ ] Confirm direct Mac distribution, Mac App Store, or both.
- [ ] Confirm whether Android remains future scope.
- [ ] Define web-client coexistence period.

**Acceptance:** approved Apple-client product brief with explicit exclusions.

#### Slice N0.2 — inventory current behavior

- [ ] Catalogue every player route, screen, dialog and navigation transition.
- [ ] Catalogue every API call, request shape, error and recovery state.
- [ ] Catalogue browser dependencies, storage keys, timers, audio and visibility behavior.
- [ ] Catalogue all keyboard, pointer and drag interactions.
- [ ] Record current responsive breakpoints and known phone failures.
- [ ] Record administration boundaries and exclude them from native v1.

**Acceptance:** traceable matrix from current behavior to migrate/replace/drop decision.

#### Slice N0.3 — production baselines

- [ ] Measure payload sizes and p50/p95 API latency.
- [ ] Measure match timeline size, frame behavior and memory in Safari/WebKit.
- [ ] Record current startup/auth/session behavior.
- [ ] Record career/save/credit support incidents and failure modes.
- [ ] Define crash, startup, performance and accessibility targets.

**Acceptance:** objective spike pass/fail budgets exist.

#### Phase N0 exit

Product scope, business value, baseline and cancellation criteria are agreed.

### Phase N1 — portable web-client foundation

This phase ships value to the web product and is not throwaway work.

#### Slice N1.1 — typed navigation and modular features

- [ ] Replace direct hash manipulation in feature code with a typed router service.
- [ ] Break `PlayerGame.tsx` into feature coordinators and view components.
- [ ] Replace `window.prompt`/`alert` with application dialogs.
- [ ] Make navigation restoration explicit and testable.

**Acceptance:** current web routes and deep links pass Playwright with no direct feature-level `window.location` writes.

#### Slice N1.2 — platform service interfaces

- [ ] Abstract secure/session storage, ordinary cache, lifecycle, external links and telemetry.
- [ ] Replace direct local/session storage access with typed stores and schema versions.
- [ ] Replace cookie parsing in feature components with an auth gateway.
- [ ] Add web adapters preserving current behavior.

**Acceptance:** core/features contain no direct browser global or cookie access.

#### Slice N1.3 — API client hardening

- [ ] Centralize request IDs, errors, timeouts and cancellation.
- [ ] Add idempotency keys and unknown-outcome lookup for mutations.
- [ ] Strengthen OpenAPI schemas and generated types.
- [ ] Add compatibility and maintenance responses.
- [ ] Add fixture-driven contract tests.

**Acceptance:** every player mutation has defined retry and conflict behavior.

#### Slice N1.4 — phone/tablet/desktop design system

- [ ] Establish shared tokens for type, spacing, color, focus and motion.
- [ ] Create distinct phone, tablet and desktop compositions.
- [ ] Replace desktop tables with phone-appropriate drill-down where needed.
- [ ] Preserve dense Mac/tablet layouts.
- [ ] Add safe-area, virtual-keyboard and orientation behavior.

**Acceptance:** all player workflows are usable at selected device sizes without horizontal page scrolling or hover-only actions.

#### Slice N1.5 — accessible interaction

- [ ] Full keyboard and visible focus on desktop.
- [ ] Semantic dialogs, tables, lists and live updates.
- [ ] Accessible non-drag lineup operation.
- [ ] Text alternatives for visual match state.
- [ ] Reduced motion and color-independent status.

**Acceptance:** automated audits pass and manual VoiceOver/Safari keyboard test evidence is recorded.

#### Slice N1.6 — PWA/installable web release

- [ ] Manifest, icons and standalone presentation.
- [ ] Cache only safe static assets and bounded read models.
- [ ] Offline/read-only messaging and update behavior.
- [ ] Add-to-Home-Screen/Dock documentation.
- [ ] Optional Web Push only with a defined user benefit and consent.

**Acceptance:** installed iPhone/iPad/Mac web-app smoke flow passes on physical devices.

#### Phase N1 exit

The web client is responsive, modular, portable and measurably better before any wrapper is chosen.

### Phase N2 — packaging bake-off

Time-box to 4–6 weeks. Production code is not authorised until the evidence review.

#### Slice N2.1 — Tauri unified spike

- [ ] Create a Tauri 2 wrapper for the production frontend build.
- [ ] Produce signed development macOS and iOS builds.
- [ ] Prove navigation, API, lifecycle, keyboard, safe area and external links.
- [ ] Prove secure credential plugin/implementation.
- [ ] Prove sandbox purchase and receipt handoff.
- [ ] Profile one full match and three consecutive matches.
- [ ] Exercise VoiceOver and Mac keyboard/window resizing.
- [ ] Build from clean CI.

#### Slice N2.2 — Capacitor iOS spike

- [ ] Create Capacitor iOS shell from the same frontend output.
- [ ] Repeat the same auth, purchase, lifecycle, match and accessibility suite.
- [ ] Identify official versus community versus custom plugins.
- [ ] Estimate ownership cost for each custom Swift plugin.

#### Slice N2.3 — Tauri macOS spike

- [ ] Produce signed/notarized development and sandboxed App Store variants.
- [ ] Implement menu, shortcuts, external links and window restoration.
- [ ] Profile memory/binary/startup against Electron if any blocker emerges.

#### Slice N2.4 — evidence review

Score actual results for:

- frame pacing, memory, thermal/battery;
- lifecycle and process-death recovery;
- secure storage and purchase correctness;
- VoiceOver/keyboard/accessibility;
- plugin maturity and native-code burden;
- clean-build/release complexity;
- developer debugging experience;
- binary size and launch time;
- framework escape/upgrade risk.

**Exit decision:** Tauri unified, split Capacitor/Tauri, SwiftUI rewrite, or cancel native packaging and retain PWA. No “continue and hope” outcome.

### Phase N3 — native session and server compatibility

#### Slice N3.1 — device sessions

- [ ] Short-lived access and rotating refresh tokens.
- [ ] Keychain-backed refresh credential.
- [ ] Device/session list and revocation.
- [ ] Suspension/password-reset/rejection revoke all native sessions.
- [ ] Separate bearer and cookie/CSRF guards.

#### Slice N3.2 — deep/universal links

- [ ] Verification, reset, invitation, payment and career links.
- [ ] Installed-app path with safe browser fallback.
- [ ] Single-use token and replay behavior.
- [ ] Malicious/unrecognized link handling.

#### Slice N3.3 — compatibility contract

- [ ] Client/platform/version headers.
- [ ] Minimum-supported and recommended-version service.
- [ ] Maintenance and feature-kill switches.
- [ ] Backward-compatible API deployment policy.

**Phase N3 exit:** signed app can safely authenticate, refresh, revoke, deep-link and survive server upgrades.

### Phase N4 — production shell and read-only vertical slice

#### Slice N4.1 — application shell

- [ ] launch, splash, authentication and account state;
- [ ] navigation and restoration;
- [ ] network/offline/maintenance/version surfaces;
- [ ] secure cache and migrations;
- [ ] settings, diagnostics and privacy controls.

#### Slice N4.2 — career library and dashboard

- [ ] list/create/load/delete careers with confirmations;
- [ ] cached read-only view;
- [ ] version/conflict display;
- [ ] process-death recovery.

#### Slice N4.3 — squad and football world

- [ ] club, squad, player detail;
- [ ] fixtures, results, tables and calendar;
- [ ] finance and board summaries;
- [ ] phone/tablet/Mac compositions.

#### Slice N4.4 — Mac integration

- [ ] application menus and shortcuts;
- [ ] title bar, resize, full screen and multiple-monitor behavior;
- [ ] pointer/hover/focus and scrollbars;
- [ ] Dock/reopen/quit semantics;
- [ ] direct-update strategy if distributing outside the Mac App Store.

**Phase N4 exit:** internal testers can use the signed apps for read-only career management with production-quality navigation and recovery.

### Phase N5 — interactive management features

#### Slice N5.1 — team selection

- [ ] formation and lineup editor;
- [ ] touch, pointer and keyboard operation;
- [ ] accessible select-and-assign alternative;
- [ ] local draft and server validation;
- [ ] stale-career reconciliation.

#### Slice N5.2 — transfers and contracts

- [ ] market browsing/filtering/pagination;
- [ ] bids, negotiations, contracts and incoming offers;
- [ ] pending/unknown command handling;
- [ ] full server-side rule enforcement.

#### Slice N5.3 — economy and living career

- [ ] finance, stadium, youth and board commands;
- [ ] manager applications, approaches and club changes;
- [ ] forced decisions and clear irreversible-action confirmation.

**Phase N5 exit:** all normal pre/post-match career actions are complete without the browser client.

### Phase N6 — match experience

**Current parity contract:** use the [visual and highlight specification](docs/The_Gaffer_iOS_Visual_and_Highlight_Spec.md) and P7 delivery slice. Preserve the default Retro players, exact kit data, stadium variants, goal/penalty cutaways, current timings, compact routine full-time flow and existing batch/replay semantics. A speculative resumable engine is a separate scope change.

#### Slice N6.1 — playback state machine

- [ ] extract presentation state from React rendering;
- [ ] immutable event timeline and deterministic seek;
- [ ] checkpoint tied to match/career/version;
- [ ] no result authority in client.

#### Slice N6.2 — pitch renderer

- [ ] responsive pitch and all 22 players;
- [ ] stable time-based interpolation;
- [ ] speed, pause, skip, text-only and reduced motion;
- [ ] lowest-device performance budgets;
- [ ] no progressive memory growth.

#### Slice N6.3 — audio and lifecycle

- [ ] user-initiated audio policy;
- [ ] interruptions, route changes, background/resume;
- [ ] mute and independent commentary/FX control;
- [ ] no audio context leak across matches.

#### Slice N6.4 — live decisions and recovery

- [ ] queued tactics and substitutions at legal server boundaries;
- [ ] forced injury/dismissal choices;
- [ ] unknown-outcome and reconnect behavior;
- [ ] termination recovery at every match stage.

#### Slice N6.5 — reports and accessibility

- [ ] report, ratings, statistics and guided flow;
- [ ] complete semantic event list;
- [ ] VoiceOver focus that does not chase animated objects;
- [ ] keyboard-only Mac match operation.

**Phase N6 exit:** full match loop passes device, lifecycle, accessibility and authority tests.

### Phase N7 — accounts, saves and commerce

#### Slice N7.1 — account completeness

- [ ] registration, verification, invitations and password reset;
- [ ] account deletion initiation and status;
- [ ] data export/privacy link;
- [ ] logout device/all devices and local-data cleanup.

#### Slice N7.2 — saves and credits

- [ ] autosave/manual save/load flows;
- [ ] credit ledger and balance freshness;
- [ ] duplicate/retry/timeout protection;
- [ ] supportable recovery states.

#### Slice N7.3 — Apple purchases

- [ ] policy-approved product model and App Store Connect products;
- [ ] StoreKit bridge and server receipt/transaction verification;
- [ ] append-only entitlement ledger;
- [ ] pending, restore, refund, revoke, duplicate and account-switch handling;
- [ ] sandbox/production separation and reconciliation job;
- [ ] Mac/iOS universal entitlement decision.

Apple's current review rules generally require Apple In-App Purchase for digital functionality, in-game currency and similar virtual goods. Regional alternatives exist but add material compliance complexity. Re-check the live [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) immediately before design and submission.

**Phase N7 exit:** no durable credit or entitlement is granted from an unverified client callback; all account/store review requirements are demonstrable.

### Phase N8 — operational hardening and beta

#### Slice N8.1 — quality matrix

- [ ] oldest/current supported iOS and macOS;
- [ ] small/large iPhone, iPad, Intel Mac if supported, Apple Silicon Mac;
- [ ] mouse, trackpad, hardware keyboard and VoiceOver;
- [ ] slow/lossy/offline/captive/changing networks;
- [ ] low disk, corrupted cache, memory pressure and forced termination.

#### Slice N8.2 — security and privacy

- [ ] native auth/commerce threat model review;
- [ ] dependency and native-plugin audit;
- [ ] log/diagnostic redaction;
- [ ] privacy manifest/labels and retention review;
- [ ] account deletion test evidence.

#### Slice N8.3 — operations

- [ ] version/crash/startup/auth/purchase dashboards;
- [ ] app-release rollback and server feature kills;
- [ ] certificate/signing/reviewer-account runbooks;
- [ ] API outage, store outage and broken-release procedures;
- [ ] support tooling for device sessions and purchase history.

#### Slice N8.4 — beta

- [ ] TestFlight and Mac beta cohorts;
- [ ] real long-career usage;
- [ ] feedback triage and product-parity review;
- [ ] no new feature scope during stabilization.

**Phase N8 exit:** store candidate meets measurable quality, security, privacy and support gates.

### Phase N9 — submission and staged launch

#### Slice N9.1 — store package

- [ ] final identifiers, signing, entitlements and sandboxing;
- [ ] screenshots, description, privacy details and age rating;
- [ ] working review account and review notes;
- [ ] purchase products visible and testable;
- [ ] direct Mac notarization/update package if applicable.

#### Slice N9.2 — phased rollout

- [ ] small initial percentage/cohort;
- [ ] daily crash, auth, command, purchase and support review;
- [ ] rollback/disable drill before expansion;
- [ ] web client remains available.

#### Slice N9.3 — stabilization

- [ ] first updates reserved for defects, policy and toolchain changes;
- [ ] compare product metrics to N0 business case;
- [ ] decide Android, deeper native rewrite or maintenance-only direction from evidence.

## 17. Slice completion standard

A native migration slice is complete only when:

- production code and configuration are present;
- affected OpenAPI and generated types agree;
- unit, contract and relevant device tests pass;
- phone/tablet/Mac layouts have recorded evidence where applicable;
- VoiceOver and keyboard effects are verified;
- background/termination and network failure behavior is tested;
- security, privacy, commerce and secret changes are documented;
- existing web behavior remains deployable;
- rollback or feature-disable behavior is known;
- no TODO carries data-integrity or purchase correctness into a later “hardening” phase.

## 18. Test strategy

### 18.1 Preserve existing tests

Keep PHPUnit, Vitest and Playwright. Wrapper work does not make them obsolete. Add:

- pure TypeScript tests for extracted core and platform interfaces;
- fixture/contract tests against Laravel;
- WebKit/browser component and responsive screenshot tests;
- shell integration tests for bridges;
- Xcode simulator tests where valuable;
- physical-device lifecycle, performance, accessibility and purchase runs;
- signed-package smoke tests.

### 18.2 Mandatory destructive-condition tests

Use isolated test accounts/data to verify:

- app killed during login refresh, save, match command and purchase;
- timeout after server committed a mutation;
- two devices mutate one career;
- reinstall with store purchase but no local credentials;
- account switch with pending purchase;
- refund after credit consumption;
- corrupted or old local cache;
- server requires app upgrade mid-session;
- device clock/time zone changes;
- Mac sleeps during a long match and wakes offline.

## 19. CI/CD and release plan

### 19.1 Shared frontend pipeline

1. Install locked npm dependencies.
2. Generate/check OpenAPI types.
3. Format, lint and test.
4. Build the web production bundle once from an immutable commit.
5. Feed the same bundle to packaging jobs.
6. Record bundle hash in every app release.

### 19.2 Apple jobs

- unsigned simulator build on every relevant change;
- signed internal iOS/macOS builds on protected branches;
- TestFlight/Mac beta candidate after quality gates;
- App Store/direct release only from an immutable tag with approvals;
- preserve dSYMs/symbols, native source maps, JS source maps, SBOM, build logs and framework/Xcode versions.

### 19.3 Secrets

- App Store Connect API key, certificates and profiles in managed CI secrets;
- production API/store keys never exposed to the web bundle;
- receipt verification secrets server-side only;
- at least two trained account/release owners;
- documented recovery and rotation drills.

## 20. Commerce, policy and review blockers

Before submission, resolve:

- classification of save/load credits and chairman entitlements;
- Apple In-App Purchase versus permitted regional alternatives;
- whether previously purchased web entitlements can be consumed and how they are described;
- restore behavior and cross-device/account linking;
- refunds, revocations and negative balance/business rules;
- account deletion and retained financial/audit records;
- reviewer access to an approval-controlled product;
- demo account that does not expire during review;
- privacy labels for account, diagnostics and purchase data;
- “minimum functionality” risk if the binary looks like an unadapted website.

Packaging technology does not solve any of these.

## 21. Estimates

Ranges assume an experienced team and no native administration or backend rewrite.

| Workstream | Person-months | Notes |
|---|---:|---|
| Product/baseline/inventory | 3–5 | Includes specification and UX decisions |
| Portable React refactor + PWA | 8–14 | Large monolith extraction and phone redesign |
| Packaging bake-off | 3–5 | Tauri unified and Capacitor/Tauri evidence |
| Native auth/contracts/server | 5–8 | Can overlap frontend work |
| Production shells/read-only | 5–8 | macOS and iOS platform behavior |
| Interactive management | 6–10 | Mostly shared frontend work |
| Match conversion/hardening | 6–10 | Highest performance/lifecycle uncertainty |
| Account/save/commerce | 6–10 | Store and server reconciliation |
| Beta/security/operations/launch | 6–10 | Physical-device and store work |
| **Reuse-first native programme** | **48–80** | Approximately 10–16 months with a 4–6 person cross-functional team |

A SwiftUI/Flutter/Kotlin/Codename One rewrite should use the higher 12–18+ month range from the companion Codename One assessment, with extra contingency for full UI parity.

## 22. Risk register

| Risk | Probability | Impact | Mitigation |
|---|---|---|---|
| Wrapper exposes desktop web UX on phone | High | High | N1 phone redesign before wrapper selection |
| Tauri iOS plugin/lifecycle gap | Medium | High | N2 bake-off; Capacitor fallback |
| Two-shell maintenance grows | Medium | Medium | Tiny platform interface; one frontend bundle; owner docs |
| Match WebKit performance/thermal failure | Medium | High | Full-match physical-device spike and budgets |
| App Store rejects commerce or thin wrapper | Medium/High | Critical | Commerce decision, native value, review evidence early |
| Same-origin cookie assumptions leak into app | High | High | Native device sessions and typed auth gateway |
| `PlayerGame.tsx` refactor destabilizes web app | High | High | Behavior inventory, incremental extraction, Playwright gates |
| Webview local data lost/evicted | Medium | High | Server authority, secure native storage for tokens, discardable cache |
| Mac app remains mobile-shaped | High | High | desktop compositions, menus, keyboard and resize acceptance |
| Framework/plugin supply-chain issue | Medium | High | minimal plugins, audits, pinned versions, SBOM and native fallback |
| Server breaks installed old clients | Medium | Critical | compatibility endpoint and backward-compatible rollout window |
| Refund/purchase race grants wrong credits | Medium | Critical | verified append-only ledger and reconciliation |
| Team lacks Swift/Rust release skills | Medium | High | two trained owners, spikes, runbooks and support budget |

## 23. Stop conditions

Stop or change strategy if:

- the business will not change the Stripe-only digital-goods flow for store compliance;
- full match playback cannot meet physical-device budgets in the selected webview;
- the wrapper needs numerous unmaintained plugins or broad native privileges;
- VoiceOver cannot use core custom interactions credibly;
- the mobile product remains a squeezed desktop application after N1;
- the team cannot reproducibly sign/build/release without one individual;
- native user testing does not demonstrate value over the installed PWA;
- ongoing native and API compatibility cost exceeds the agreed business case.

The correct outcome of a spike may be “ship the PWA and stop.” That is a valid product decision, not a technical failure.

## 24. Immediate next actions if planning is approved

1. Create the Apple-client product-spec companion and ADR placeholders.
2. Decide full client/companion, match orientation, iPad and Mac distribution.
3. Decide commerce direction before coding a store UI.
4. Complete the route/action/API/browser-dependency inventory.
5. Baseline real match payload/performance and phone usability.
6. Begin incremental `PlayerGame.tsx` extraction with web regression tests.
7. Add platform service interfaces and web adapters.
8. Strengthen OpenAPI/native session design.
9. Ship the responsive PWA slice.
10. Run the time-boxed Tauri versus Capacitor/Tauri bake-off.
11. Review measured evidence and approve one strategy.
12. Only then create the production native project and phase schedule.

## 25. Final recommendation

The safest path is not to start with Xcode, Rust, Java, Dart or Kotlin. It is to make the existing React client portable, phone-capable and explicit about its platform dependencies while preserving the Laravel server as authority. That work has immediate web value and prevents the native shell from becoming a hiding place for existing desktop assumptions.

After that foundation, Tauri 2 deserves the first unified macOS/iOS spike because it can reuse the current Vite frontend on both targets. Capacitor iOS plus Tauri macOS is the pragmatic fallback if Tauri's iOS evidence is weaker. SwiftUI is the correct alternative when first-class Apple experience matters more than reuse. Flutter or Kotlin/Compose are credible cross-platform rewrites when Android is strategic. Codename One is viable when Java is mandatory, but it is not the fastest packaging route for this React codebase.

Whatever shell wins, the difficult work remains product design, authority, payments, recovery, accessibility and operations. Treat this as a new client programme with phase gates, not a packaging task.
