# Offline-First Room Booking Board

A room diary for a rural homestay or small hotel, kept on one phone. Enter a booking —
room, guest, dates, nightly rate — and before it saves the app checks the room is free on
every night of the stay. A clash is **blocked**, with the conflicting booking named, so you
cannot double-book by accident. It works with no signal, and it prepares a quote or an
availability list for you to share on WhatsApp yourself.

Explainer site: **[docs/index.html](docs/index.html)** ·
part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/).

## What it does

- **Blocks double-booking.** A room taken on any night of a stay cannot be booked again for
  those nights. The clashing stay is shown; the save is refused. Editing a booking re-checks
  the new dates against every *other* booking.
- **Counts hotel nights correctly.** The check-out morning is free, so a new guest can check
  in the day another leaves. Nights are a difference of calendar days, so no time-zone or
  daylight-saving shift can add or drop a night.
- **Quotes with exact money.** Total is `rate × nights`, held in whole paise / centavos —
  never a floating-point amount. Typed rates accept `1,800` and `1,00,000`, and refuse a
  mangled number rather than guessing.
- **Shares availability and quotes.** Pick any date range, see which rooms are free, and
  copy or share the list — or a per-booking quote. The app **never sends** anything itself.
- **Offline, private, no account.** No sign-up, no server, no analytics, no network calls.
  Guest names and phone numbers stay on the phone.

## Who it's for

Homestays and small hotels with 3–15 rooms in low-connectivity areas of India and the
Philippines, run today on a paper diary and a WhatsApp group. Built for a cheap phone at the
front desk: large tap targets, large numbers, no tutorial, works in aeroplane mode.

## The named rules it implements

This tool prints **no statutory rate, threshold or deadline** — the only money in it is the
room rate *you* type. What the law touches here is **guest personal data**. The rows below
were checked against the dated sources shown; open them before relying on a figure.

| Rule | What the tool does about it | Source | As of |
| --- | --- | --- | --- |
| **Digital Personal Data Protection Act, 2023 & DPDP Rules, 2025** (G.S.R. 846(E)), India — **not yet in force**; main duties (notice, consent, security, breach reporting, 1-year minimum retention of processing logs) begin **≈13 May 2027** (18 months after the 15 Nov 2025 gazette). Until then the older IT Act s.43A / 2011 rules apply. | Keeps all guest data on-device with no network calls; words its privacy posture as *getting ready for May 2027*, **not** as a duty that already applies. No breach-reporting or consent-manager feature is claimed. | [MeitY DPDP Rules notification (PDF)](https://www.meity.gov.in/static/uploads/2025/11/53450e6e5dc0bfa85ebd78686cadad39.pdf) · [Khaitan & Co note (PDF)](https://www.khaitanco.com/sites/default/files/2025-11/ERGO%20-%20Digital%20Personal%20%20Data%20Protection%20Rules%20-%2015%20November%202025.pdf) | 2026-12-22 (Open MSME `law_check`, confirmed by a second agent) |
| **Data Privacy Act of 2012 (RA 10173)**, Philippines — already in force; requires a personal-information controller to protect guests' personal data. | Holds guest data on one offline device, makes no outbound calls, and names in-app who can read the file. Does not claim to make you compliant. | [National Privacy Commission](https://privacy.gov.ph/data-privacy-act/) | Cited by name/number (well-established law); not re-verified in this build |

> The responsibility for guest data is the operator's. This tool helps by keeping the data
> local and offline, but it is not legal advice and does not make anyone compliant.

## Install and run

Flutter 3.44 or newer.

```sh
flutter pub get
flutter run                 # on a connected phone or emulator

flutter test                # all the clash, date and money rules
flutter analyze
dart format --output=none --set-exit-if-changed .

flutter build apk --release # Android
flutter build ios --release # iOS, on a Mac with Xcode
```

The code is laid out as pure domain logic (`lib/domain/`, no Flutter imports — the clash,
date and money rules live here and are unit-tested), a thin local store (`lib/data/`, one
JSON document via `shared_preferences`), and the screens (`lib/ui/`).

## Scope and accuracy — what it does NOT do

- **It does not sync across phones.** There is no server, so two phones cannot share one
  board; each keeps its own and they drift apart. The clash check only knows the bookings on
  *its* phone. Keep the board on one phone. (The catalog entry's "syncs when a connection
  returns" is not possible without a backend, and is not pretended here.)
- **There is no cloud backup.** If the phone is lost or wiped, the board is gone. The CSV
  export is the only backup, and it is manual.
- **It does not send messages.** It prepares a quote or availability list; you send it from
  your own WhatsApp / SMS / email.
- **It is not a tax invoice**, a deposit collector, or an OTA calendar connector. See the
  sibling Open MSME tools *Hotel Room GST Rate & Tax-Invoice Helper*, *No-Show Deposit &
  Policy Collector*, and *OTA Calendar Sync Guard*.
- **It is not legal or tax advice**, and it does not make you compliant with any law.
- A **damaged save file is refused**, not opened as an empty (and falsely "all free") board.
- The balances and availability are only as good as the bookings you enter.

Part of **[Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/)** — open-source
software for micro and small businesses in India and the Philippines. MIT licensed.
