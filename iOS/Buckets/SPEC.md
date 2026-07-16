# Buckets — Sinking Funds

**App Store Title:** Buckets: Sinking Funds
**Subtitle:** Save for what matters
**Bundle id:** com.shimondeitel.buckets
**iCloud container:** iCloud.com.shimondeitel.buckets
**Pro product:** buckets_pro_unlock ($0.99, non-consumable)
**Platform:** iOS 17+, iPhone only, portrait. Native Swift + SwiftUI + SwiftData. Built with XcodeGen.

## What it is

Buckets is a sinking-fund tracker. You create named "buckets" for upcoming expenses
(Vacation, Car repair, Holidays), give each a target and a planned per-period amount, then
log deposits over time. Each bucket shows a live progress bar and celebrates 25/50/75/100%
funding milestones. Unspent planned money can roll forward automatically (Pro).

100% offline-first. The only backend is Apple: Sign in with Apple for identity and CloudKit
(SwiftData private-DB mirror) for cross-device sync plus a small public paid-status record for
owner visibility. No servers, no third-party SDKs, no AI, no analytics, no ads.

## Permissions

ZERO device permissions. No camera, photos, microphone, location, contacts, health, motion or
files. Sign in with Apple + iCloud/CloudKit only.

## Free vs Pro

| | Free | Pro ($0.99 one-time) |
|---|---|---|
| Buckets | up to 3 | unlimited |
| Log deposits / withdrawals | yes | yes |
| Progress bars + milestones | yes | yes |
| Ledger history | last 5 entries | full history |
| Auto-roll rules | no | yes |
| Share a bucket summary | no | yes |

Pro is **never** stored as truth — it is derived live from StoreKit 2
`Transaction.currentEntitlements`. Defense-in-depth: `addBucket` enforces the free cap and
`autoRoll`/auto-roll application are forced off for non-Pro users in the model layer.

## Data model (SwiftData, CloudKit-compatible)

- **Bucket** — `id, name, iconName, target, recurringAmount, createdAt, sortIndex, autoRoll`,
  cascade relationship to its `deposits`. All properties have defaults and there are no unique
  constraints (required for CloudKit mirroring). Balance/progress are derived from the ledger.
- **Deposit** — `id, amount (negative = withdrawal), date, note, isAutoRoll`, optional back-link
  to its `Bucket`.

Balances, fractions, milestones and "periods to target" are computed, never persisted.

## Screens

1. **Home** — summary tiles (total saved, all targets, count), a card per bucket with icon,
   amount saved/target and a progress bar. Add (+) and Settings in the nav bar. Empty state for
   first run. Free users see a "3 of 3 free buckets" upsell footer.
2. **Bucket detail** — progress ring, balance, remaining/target, plan stats, "Log a deposit",
   and the ledger. Free users see the last 5 entries with a Pro upsell for full history. Menu:
   Edit / Share (Pro).
3. **Add / Edit bucket** — quick-start templates (bundled `starters.json`), name, icon grid,
   target, planned per-period amount, and the auto-roll toggle (Pro-gated). Estimated periods to
   target shown in the footer.
4. **Settings** — Pro status / unlock / restore, saving period (weekly / biweekly / monthly),
   theme, account (Sign out, Delete account with full data wipe), privacy link, version.

Plus **Onboarding** (Sign in with Apple) and **Paywall**.

## Pure logic (`Funding.swift`)

`fraction`, `crossedMilestone`, `nextMilestone`, `newlyCrossed`, `remaining`,
`periodsToTarget`. All dependency-free and unit-tested.

## Bundled content

`Buckets/Resources/starters.json` — 12 original, factual sinking-fund category suggestions
(name + SF Symbol + sensible target/recurring). No copyrighted text, family-friendly.

## Tests

- `BucketsTests.swift` — funding math + store identity (7 cases).
- `BucketsModelTests.swift` — free cap, deposit ledger/balance, milestone returns, auto-roll Pro
  gating + period idempotency, delete-all (6 cases).

## Build

```
rsync -a --delete "<Drive>/Buckets/iOS/" /tmp/buckets_build/
cd /tmp/buckets_build && xcodegen generate
xcodebuild -project Buckets.xcodeproj -scheme Buckets -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -derivedDataPath /tmp/buckets_dd CODE_SIGNING_ALLOWED=NO build
```
