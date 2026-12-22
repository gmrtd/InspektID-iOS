# Third-party notices

Inspekt.ID's own source code is licensed under the [MIT License](LICENSE). The app is built with the third-party components below, each under its own licence. None of them is copied into this repository: Swift Package Manager downloads them when you build, and the licence texts are in each package's repository.

## Swift packages

Versions are the ones pinned in `InspektID.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`.

| Package | Version | Licence | Linked into the app? |
|---|---|---|---|
| [GmrtdKit (gmrtd-ios)](https://github.com/gmrtd/gmrtd-ios) | 1.4.11 | MIT | Yes |
| [gmrtd](https://github.com/gmrtd/gmrtd) (`Gmrtd.xcframework`, via GmrtdKit) | 1.12.0 | MIT | Yes |
| [firebase-ios-sdk](https://github.com/firebase/firebase-ios-sdk): FirebaseCore, FirebaseAnalyticsCore, FirebaseCrashlytics | 13.2.0 | Apache-2.0 | Yes |
| [GoogleAppMeasurement](https://github.com/google/GoogleAppMeasurement) (binary, used by Firebase Analytics) | 13.2.0 | Apache-2.0 (see the package for Google's terms) | Yes |
| [GoogleDataTransport](https://github.com/google/GoogleDataTransport) | 10.1.1 | Apache-2.0 | Yes |
| [GoogleUtilities](https://github.com/google/GoogleUtilities) | 8.1.5 | Apache-2.0 | Yes |
| [Promises](https://github.com/google/promises) | 2.4.1 | Apache-2.0 | Yes |
| [nanopb](https://github.com/firebase/nanopb) | 2.30910.1 | zlib | Yes |
| [interop-ios-for-google-sdks](https://github.com/google/interop-ios-for-google-sdks) | 101.0.0 | Apache-2.0 | Yes |
| [app-check](https://github.com/google/app-check) | 12.1.0 | Apache-2.0 | No (resolved by Firebase) |
| [abseil-cpp-binary](https://github.com/google/abseil-cpp-binary) | 1.2025051202.0 | Apache-2.0 | No (resolved by Firebase) |
| [grpc-binary](https://github.com/google/grpc-binary) | 1.83.1 | Apache-2.0 | No (resolved by Firebase) |
| [gtm-session-fetcher](https://github.com/google/gtm-session-fetcher) | 5.3.1 | Apache-2.0 | No (resolved by Firebase) |
| [leveldb](https://github.com/firebase/leveldb) | 1.22.5 | BSD-3-Clause | No (resolved by Firebase) |
| [google-ads-on-device-conversion-ios-sdk](https://github.com/googleads/google-ads-on-device-conversion-ios-sdk) | 3.8.0 | Apache-2.0 | No (resolved by Firebase) |

Swift Package Manager resolves every dependency of the Firebase package, but only the products listed as linked are built into the app. Firebase is used only when a `GoogleService-Info.plist` is present (official builds); see the README.

## Inside the gmrtd library

`Gmrtd.xcframework` is built from the [gmrtd](https://github.com/gmrtd/gmrtd) Go library, and includes:

- **Go modules:** `github.com/aead/cmac` (MIT), `github.com/fxamacker/cbor/v2` (MIT), `github.com/x448/float16` (MIT), `golang.org/x/mobile` and other `golang.org/x` modules (BSD-3-Clause), `github.com/osanderson/brainpool` (a fork of `github.com/ebfe/brainpool`), and the Go standard library and runtime (BSD-3-Clause).
- **CSCA trust anchors:** the German master list published by the BSI ([bsi.bund.de](https://www.bsi.bund.de/SharedDocs/Downloads/DE/BSI/ElekAusweise/CSCA/GermanMasterList.html)), the Dutch master list ([npkd.nl](https://www.npkd.nl/masterlist.html)), and Indonesia's 2010-series CSCA certificates ([imigrasi.go.id](https://www.imigrasi.go.id/csca)). Together they cover 129 countries and territories, plus the EU. These are public certificates for verifying passport signatures.
- **Sample document:** data structures from the ICAO Doc 9303 Part 10 worked examples, used by the in-app sample document. Its photo and signature images are gMRTD placeholder graphics, not images of a person.

See the gmrtd repository for details and licence texts.

## Apple frameworks

The app uses Apple's system frameworks (UIKit, CoreNFC, Vision, AVFoundation and others), which are part of iOS and are not redistributed here.
