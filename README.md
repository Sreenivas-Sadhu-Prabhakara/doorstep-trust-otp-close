# Doorstep Trust & OTP Close

Tell the customer **who is coming** before the knock, and close the job only on a code **the
customer alone was given**. For home-service firms in India and the Philippines: AC, appliance,
plumbing, pest control, internet, gas.

Explainer site: **[docs/index.html](docs/index.html)** ·
part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/).

> **Read this first.** The person reading the card this app writes is often a woman on her own
> or somebody elderly, deciding whether to open their front door to a stranger. Every claim in
> this README is deliberately narrow, and the app says the same narrow things on screen. An
> overclaim here is not a compliance problem. It is a safety problem.

## What it does

### 1. A card that is exact about what it proves

The customer gets the technician's **name, photo and ID number** before the visit.

**What that proves:** what the service firm entered — the name, photo and ID number of the
person they say they assigned to this visit.

**What it does not prove:** that the person at the door *is* that person. This app runs **no
face check, no fingerprint check and no background check**, and has no way to reach the firm to
ask. Nobody has been checked against any official record. The ID number is the firm's own staff
number, not a government one.

So the card tells the customer to do the one check that works at a door:

> Compare the photo with the person in front of you yourself, before you open the door. If the
> face, the name or the ID number does not match, do not let them in. Ask them to wait outside
> and call the firm on the number you already have — not a number they give you.

A card with no photo says **NO PHOTO ATTACHED**, in those words. A card with no photo must never
look like a card with one.

This app never uses the phrases *verified identity*, *identity assurance* or *verified
technician*, nor nine more like them. [`test/disclosures_test.dart`](test/disclosures_test.dart) sweeps
every source file, the README and the docs page to keep it that way.

### 2. Live location — your phone, not this app

Live location sharing needs a server that keeps updating a map for the person watching. This app
has no server and makes no network calls, so **it cannot do this and does not pretend to**. A
location shown by an app that cannot refresh it is worse than none, because the person watching
believes it is current.

Instead the card walks the customer through their **own phone's** feature, by its real name:
WhatsApp *Share live location*, Google Maps *Location sharing*, iPhone *Find My*. Those keep
working once the phone is in a pocket, which no local-only app can.

### 3. A code the technician's side cannot read

If the technician's app can see or regenerate the visit code, the close is theatre. So:

| Step | Where | What it holds |
| --- | --- | --- |
| Code generated from `Random.secure` | office device | the code, in a store **outside** the register |
| Card with the code sent to the customer | office device → customer | the app writes it; **a person sends it** |
| Assignment handout | office → technician phone | customer, address, time. **No code, no hash, no commitment, no salt** |
| Code typed in at the door | technician phone | the attempt, and nothing to check it against |
| Close report | technician phone → office | the submitted digits and the technician's chain head |
| Verdict: matched / did not match | office device | the only place a comparison ever happens |

A technician's phone that could answer *"wrong code, try again"* would have to hold something to
check against — and a six-digit code behind any local hash is brute-forced in a fraction of a
second by whoever holds the phone. There is nothing to hold, so there is nothing to attack.

**A device is the office *or* a technician**, chosen on first run. That is not a display
setting: in technician mode the app keeps no code store at all and never writes one, and
changing the role erases everything on the device.

[`test/otp_secrecy_test.dart`](test/otp_secrecy_test.dart) runs the real flow through both
stores and then hunts the issued code — plus six hash and encoding forms of it — through the
handout, the whole serialised technician register and the close report.

**The honest limit of all this.** The guarantee is *architectural*: nothing on the technician
side holds the code or anything derived from it, so there is nothing there to read or brute
force. It is not a cryptographic guarantee against the firm itself, and it depends on the two
apps being on two devices. **Put both roles on one phone and everything is on that phone.** The
app says this on its first screen and in About.

### 4. What a matched code proves — exactly

**That somebody at the premises gave the technician the code at that time.** It does **not**
show that the work was done, that it was done well, or that the person who read out the code was
the customer.

Three attempts per visit. Each one is recorded whether it turns out right or wrong. A malformed
code is refused *without* using up an attempt. A correction can never change what was typed in or
which attempt it was — otherwise the limit would be a formality, and the constructor refuses to
build such an event at all.

### 5. Four endings, and only one is a finished job

| Outcome | Completed job? |
| --- | --- |
| **Not closed** | no |
| **Code submitted, NOT yet checked** | no — the office has not compared it |
| **Closed with a matched code** | **yes — the only one** |
| **Code did NOT match** | no |
| **Closed WITHOUT a code** (reason recorded, unchecked) | no |

`CloseOutcome.isCompletedWithCode` is true for exactly one of the five, there is deliberately no
grouping that lumps the others in with it, and no two outcomes share a label. The three that
need somebody to look at them sort to the top of the list.

An **unchecked submission outranks everything except a match**: one of those codes may yet be the
right one, so the visit stays pending — never failed, never closed — until the office has looked.

### 6. An append-only, hash-chained register

No edit path, no delete path, no back-dating. A mistake is fixed by appending a **correction**
that names the event it supersedes; both stay visible. Every stage, every attempt count and
every outcome is **replayed** from the events, never stored as a status field somebody could set.

Each event is sha256-hashed with the hash of the event before it, so altering, dropping or
reordering a stored event breaks the chain from there on, and *Check the chain* names the event
where it breaks and why. The canonical form carries a version tag, `doorstep-entry-v1`, so a
later field can be added without every chain already written verifying as broken.

**What the chain does not show:** only that the file has not been altered since it was written on
this device. Not that an event was true when written, not that a false event cannot be written in
the first place, and it is **not a signature** — no outside party holds a copy, so a register
deleted and started again leaves no gap to find.

**Recorded** time (this device's clock) and **stated** time (what somebody typed in) are separate
fields, labelled separately wherever they appear. The device clock can itself be wrong or changed.

## Who it's for

Service firms doing home visits in India and the Philippines that want a trust edge at the door,
and that today phone the customer, or send nothing at all. It needs no server, no subscription
and no internet connection.

## The named rules it implements

This tool implements **no statutory calculation**: there is no rate, slab, threshold, deadline,
form number or prescribed layout in it, so there is nothing here that could be out of date.

Two laws are relevant context, named in full and with no section numbers invented:

| Named law | Why it is mentioned |
| --- | --- |
| Digital Personal Data Protection Act, 2023 (India) | Technician photos and ID numbers, and customer names, addresses and visit times, are personal data it governs. |
| Data Privacy Act of 2012, Republic Act No. 10173 (Philippines) | The same data, in the Philippine market. |

**Keeping that data on one device does not by itself make any firm compliant with either law, and
this tool makes no such claim.** It is not a licence, a registration or a police verification.

## Install and run

Flutter 3.44 or newer with Dart 3.12.

```sh
flutter pub get
flutter create --platforms=android,ios .   # the repo ships no platform folders
flutter run                                # on a connected phone

flutter test                               # 132 tests
flutter analyze
dart format --output=none --set-exit-if-changed .
```

Install it **twice**: once on the office phone or tablet, once on each technician's phone. One
device, one side — the app asks which on first run.

The app asks for the camera the first time you attach a technician photo. Refuse it, or run on a
device with no camera, and a technician is recorded with no photo and every card for them says so.

## Where the data is stored, and who can read it

One JSON file and a `photos/` folder in the app's own private directory:

- Android — the app's internal files directory (`getApplicationDocumentsDirectory`), not shared
  storage and not the gallery.
- iOS — the app's Documents directory.

The exact path is shown on the About screen. Nothing else, and nowhere else.

**Who can read it:**

- Anyone who can **unlock the device**. There is no app passcode and the file is not encrypted.
- Anyone who can **restore a device backup** — iCloud or iTunes backup on iOS, Google backup or
  an `adb` backup on Android, where the platform includes it.
- Anyone the operator **shares an export with**, by their own choice, through the share sheet.
- On a rooted or jailbroken device, any app with root.

**Who cannot:** this project, Open MSME, any server, any analytics service. The app makes **no
network call of any kind** — no account, no sync, no telemetry, no crash reporting, no font
fetch. [`test/domain_purity_test.dart`](test/domain_purity_test.dart) sweeps the source for HTTP
clients, sockets, `dart:html` and URL launchers, and the pubspec for any dependency that could
reach a network.

Photo files are named after the sha256 of their own bytes, so **no name and no ID number ever
appears in a file name**. Exported file names carry a date and nothing else. Nothing is written
to a log.

Deleting the app deletes the register. *Erase everything on this device* in About does it
immediately, after confirming.

## The files this app writes

Three leave the office device and one comes back: the **customer card** (plain text), the
**assignment handout**, the **close report**, and a text copy of the **register**.

**These are this tool's own working layouts.** There is no standard here, nobody prescribes them,
and no other software reads them. They are all in one file,
[`lib/domain/assignment.dart`](lib/domain/assignment.dart), and the app says the same thing on
screen wherever one is produced: do not file it, and do not expect other software to accept it.

Every parse failure names exactly what is wrong — including telling you when you have pasted a
close report into the handout box, or the other way round. Nothing is guessed and no field is
defaulted into place, because a technician left with an empty list that looks like a quiet day is
the worst failure this app could have.

## How the code is laid out

```
lib/
  domain/   pure Dart: every rule, no Flutter imports, unit-tested
  data/     the one file on the device, the camera, the share sheet, the store
  ui/       screens and the bottom sheets that take input
test/       132 tests
docs/       the explainer site published with GitHub Pages
fonts/      bundled Roboto + its Apache 2.0 licence
```

| File | What it owns |
| --- | --- |
| `domain/otp.dart` | Code generation, well-formedness, constant-time comparison, the attempt limit |
| `domain/events.dart` | The event record and the frozen canonical form of `doorstep-entry-v1` |
| `domain/register.dart` | The append-only register, chain verification, the replay, the five outcomes, the code vault |
| `domain/hash_chain.dart` | sha256 chaining and the **version-tagged** canonical form |
| `domain/assignment.dart` | **Every file layout, in one file**: card, handout, close report, register text |
| `domain/disclosures.dart` | The sentences the UI must not soften, and the words it must never use |
| `domain/dates.dart` | Date labels and reading a typed appointment time |

`lib/domain/` imports no Flutter, no storage and no plugins, so it runs and is tested without a
device — [`test/domain_purity_test.dart`](test/domain_purity_test.dart) enforces this.

## Proving it makes no outbound request

Roboto is bundled under `fonts/` and **must stay registered as the family `Roboto`**: the web
engine downloads its own copy from `fonts.gstatic.com` whenever no asset font by that exact name
is registered, whatever font the theme asks for. Every UI string is ASCII for the same reason —
the engine fetches a Noto fallback *per character* for glyphs it thinks are not covered, and one
em dash, middle dot or curly apostrophe is enough to trigger it.
[`test/ascii_strings_test.dart`](test/ascii_strings_test.dart) guards both, with an empty pinned
allow-list, and proves the scanner works by planting a non-ASCII literal in a sample.

**No web build is committed**, so nothing ships pointing at a CanvasKit CDN. To check for
yourself, scaffold a throwaway web target and serve a self-hosted build:

```sh
flutter create --platforms=web .                  # throwaway, git-ignored
flutter build web --release --no-web-resources-cdn
cd build/web && python3 -m http.server 8000       # the network tab must stay empty
```

**That check was run in headless Chromium before this release, against this page and the built
app, and both made zero requests outside localhost and logged zero console errors.**

## Dependencies, and why each one is here

Four, plus the Flutter SDK and the lint rules.

| Dependency | Why |
| --- | --- |
| `flutter` | The SDK. |
| `crypto` | `sha256` for the hash chain and for binding a photo to the event that records it. |
| `image_picker` | The only way to reach the platform camera and photo library from Dart. The photo is the field the customer actually compares. |
| `path_provider` | The app's own private directory. Without it there is nowhere private to put a photo. |
| `share_plus` | Opens the system share sheet so a person can pass the card, a handout or a report to *their own* chat app. The app deliberately has no way to send anything itself. |
| `flutter_lints` | Lint rules, development only. |

No state management, HTTP, URL-launcher, analytics, crash-reporting, date or i18n package. State
is one `ChangeNotifier` behind an `InheritedNotifier`; dates are a few tested functions.

## Scope and accuracy — what it does NOT do

- **It checks nobody.** No face check, no fingerprint, no background check, no official record
  behind any name or number on a card. It repeats what the firm typed in.
- **It shares no live location**, and cannot without a server. Use the phone feature it points at.
- **It sends nothing.** No SMS, no WhatsApp, no email, no network call of any kind. Every message
  is prepared for a person to send, and only a person can mark one sent. "Prepared" and "marked
  sent by hand" are separate states and the app never shows the first as the second.
- **It syncs nothing.** The office register and each technician register are separate files on
  separate devices, joined only by handouts and reports you pass by hand. Two devices cannot see
  each other, and there is no way to make them.
- **It takes no backup.** Lose or wipe a device and its register goes with it. Share the register
  out now and then; that is the only backup, and you have to remember to take it.
- **A matched code proves no work was done**, or done well.
- **The chain does not stop a false entry** being written. It shows a file was not altered after
  the fact, nothing more, and only for as long as somebody keeps the file.
- **A six-digit code** gives a stranger roughly a one-in-a-million chance per try, across three
  tries. That is not nothing, and it is not security either.
- **Nothing is encrypted.** See "who can read it" above.
- **No scheduling, routing, invoicing, payments, ratings, dispatch optimisation or customer app.**
  It does one thing at one door.
- **English-only interface.**
- **It is not a licence, a registration or a police verification**, and using it does not make any
  firm compliant with anything.

MIT licensed.
