# MossNostrKit

MossNostrKit provides Nostr protocol models, cryptography, and Relay client
runtime for applications on Apple platforms.

MossNostrKit 0.3.0 is the current preview release. Public APIs may change
before 1.0.0.

## Products

| Product | Description |
|---|---|
| `MossNostrKit` | Identities, identifiers, events, encryption, Relay wire models, filters, response decoding, and shared Relay protocols |
| `MossNostrKitRelay` | Combine-based Relay clients, connection lifecycle, pools, subscriptions, diagnostics, and logging |

`MossNostrKitRelay` depends on `MossNostrKit`. Targets that only need protocol
models or wire formats can depend on `MossNostrKit` without linking the Relay
runtime.

## Requirements

- iOS 15 or later
- macOS 11 or later
- Xcode 15 or later
- Swift 5.9 or later

## Installation

In Xcode, select **File > Add Package Dependencies** and enter:

```text
https://github.com/MosaviOrg/MossNostrKit.git
```

For a package manifest, add:

```swift
.package(
    url: "https://github.com/MosaviOrg/MossNostrKit.git",
    from: "0.3.0"
)
```

Then add the products required by each target:

```swift
.product(name: "MossNostrKit", package: "MossNostrKit")
.product(name: "MossNostrKitRelay", package: "MossNostrKit")
```

Use an immutable semantic version tag for release builds.

## Security

Decoded events must have their IDs and signatures verified before they are
treated as authenticated data. Applications are responsible for secure
private-key storage and must not record private keys, decrypted content, or
authentication material in logs.

Full Relay message logging is disabled by default and should not be enabled in
production or distributed builds.

Report vulnerabilities according to the [Security Policy](SECURITY.md).

## Development

See [CONTRIBUTING.md](CONTRIBUTING.md) for the contribution workflow and
required validation.

```bash
swift build
swift test
```

The [`Example`](Example) directory contains an iOS SwiftUI application that
demonstrates connecting to a Relay and publishing a signed event.

## License

Copyright (C) 2026 Mosavi

MossNostrKit is licensed under the GNU Affero General Public License v3.0. See
[LICENSE](LICENSE).

Third-party or derived material remains subject to its applicable upstream
terms. See [Third-Party Notices](THIRD_PARTY_NOTICES.md).

## Code of Conduct and Trademarks

Everyone taking part in this project is expected to follow the
[Code of Conduct](CODE_OF_CONDUCT.md). "Mosavi", the Mosavi logo, and the
Mosavi app icons are trademarks and are not licensed under the AGPL; see
[TRADEMARKS.md](TRADEMARKS.md) before publishing a fork.
