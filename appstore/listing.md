# ChapterOnce — App Store Connect listing pack (PREPARED, not submitted)

Copy mirrors the filed Google Play listing for the same app (source:
`/home/hatch/workspace/google-play-apps/reading-log/release/listing/listing-text.md`),
with store wording adapted for the App Store. Pricing parity verified
2026-12-09 from the BUILD-RECORD + FILING record: FREE + $0.99 `pro_unlock`
(product "ChapterOnce Pro", ACTIVE on Play at $0.99 since the 2026-11-18 filing).

## Identity
- **Name:** `ChapterOnce: Reading Log` (24)
- **Subtitle:** `No account, no feed, no ads` (27)
- **Bundle ID:** com.mergifystudios.chapteronce
- **SKU:** chapteronce-ios
- **Categories:** Books (primary) / Reference (Play: Books & Reference)
- **Price:** Free app + one $0.99 non-consumable IAP `pro_unlock` (StoreKit product submitted with the version; paywall screenshot in the review pack). No subscriptions.
- **Age rating:** expected 4+ (questionnaire at submission; no objectionable content — Play IARC: Everyone).

## Promotional text (170 chars)
Your reading is not content. A private reading log — no account, no feed, no ads. Track books, pages and streaks on-device only. Pro is $0.99 once, no subscription.

## Description
Your reading is not content.

ChapterOnce is a private reading log for people who left the big social trackers behind. No account. No feed. No followers. No recommendations engine deciding what you should read next. Just your books, your pages, and a streak that is yours alone.

HOW IT WORKS
• Add the books you own — print, ebook, or audio — with the page count or length, a cover color, and an optional ISBN you type by hand.
• Tap start when you sit down to read; tap stop when you put the book down. Or just log the page you reached.
• ChapterOnce remembers the page, the minutes, and your reading streak.
• Finish a book, rate it, and keep your private notes and favorite quotes next to it.
• An optional daily reading reminder is scheduled and delivered entirely on your device.

PRIVATE BY CONSTRUCTION
ChapterOnce collects nothing. There is no account, no server, and no ads — your library never leaves your phone through the app. Nothing to sign up for, nothing tracking you, nothing to sell. Your reading history stays on your device, in your control, exportable whenever you want it.

FREE, FOREVER
• Up to 10 books
• Session timer + page logging
• Reading streaks
• Basic stats — finished, pages, time

PRO — $0.99, ONE TIME (no subscription, ever)
• Unlimited library
• Private notes & favorite quotes collection
• Full stats — per month and per year, longest streak, format split
• CSV export of your whole library
• Backup & restore — your data, in a file you own

Built by Mergify Studios. One person, one price, no games: the social trackers charge you attention forever; ChapterOnce charges ninety-nine cents once.

## Keywords (100 chars)
book tracker,reading streak,book log,reading journal,library,reading habit,books

## URLs
- **Privacy Policy URL:** https://mergifystudios.com/chapteronce/privacy.html (live, verified at the Android filing)
- **Support URL:** https://mergifystudios.com/ (fleet site; app page where published)

## App Privacy label
Data Not Collected — the app is fully on-device (localStorage only), no
accounts, no analytics, no network calls in the shipped core. The daily
reading reminder is a local notification scheduled on-device. Declare
"Data Not Collected" at submission.

## App Review Information
- **Sign-in required:** No.
- **Notes:** see the app's BUILD-RECORD-IOS.md for the bridge surface and
  the iOS cuts applied to the core. Pro unlock is the `pro_unlock`
  non-consumable ($0.99); the More tab shows the paywall. Promo-code entry
  does not exist in the iOS build (fleet rule).
