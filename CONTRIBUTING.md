# Contributing

Thanks for your interest in Inspekt.ID. Bug reports, fixes and improvements are welcome.

## Before you start

- **Security issues:** don't open a public issue. See [SECURITY.md](SECURITY.md).
- **Chip reading or verification bugs** (a document that won't read, a wrong verification result) may belong in [gmrtd](https://github.com/gmrtd/gmrtd) or [GmrtdKit](https://github.com/gmrtd/gmrtd-ios). If you're not sure, open an issue here.
- **Larger changes:** open an issue first to discuss the approach.

## Never share real document data

Issues, pull requests, test fixtures and screenshots must not contain real passport or ID card data: no names, MRZs, CANs, document numbers, dates of birth, photos, chip dumps or `.gmrtd` exports of real documents. Use the in-app sample document, ICAO specimen data (issuing state `UTO`), or made-up values. If you're reporting a read failure, the error message and the document's issuing country and type are usually enough.

## Development setup

See [Getting started](README.md#getting-started) in the README. Tap **Try Sample Document** on the Simulator Home screen to exercise the result screens and history. Debug builds also accept `-ShowSampleDocument` at launch. Reading a real chip needs an iPhone with NFC and a paid Apple Developer Program membership.

## Pull requests

- Keep each pull request focused on one change.
- Add or update unit tests in `InspektIDTests` where behaviour changes. Run them with the command in the README; CI runs the same tests on every pull request.
- Follow the existing code style (UIKit, programmatic layout, no third-party UI dependencies).
- Keep the user-facing privacy and security wording accurate: if you change what the app stores, sends or shows as verified, update the README, the About screen and the relevant explanations.
- Don't add new analytics events or parameters that could contain personal or document data.
- Don't commit `GoogleService-Info.plist`, `Config/Local.xcconfig`, signing certificates or provisioning profiles.

## Licence

By contributing, you agree that your contributions are licensed under the [MIT License](LICENSE). Contributions don't grant any rights to the Inspekt.ID name or branding (see [TRADEMARKS.md](TRADEMARKS.md)).
