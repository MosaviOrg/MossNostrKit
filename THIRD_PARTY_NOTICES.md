# Third-Party Notices

MossNostrKit uses the following open-source packages through Swift Package
Manager. Each package remains subject to its own license terms.

| Package | Resolved version | License | Source |
|---|---:|---|---|
| secp256k1.swift | 0.19.0 | MIT | [GigaBitcoin/secp256k1.swift](https://github.com/GigaBitcoin/secp256k1.swift) |
| CryptoSwift | 1.10.0 | CryptoSwift license | [krzyzanowskim/CryptoSwift](https://github.com/krzyzanowskim/CryptoSwift) |
| logger-ios | 1.1.0 | MPL-2.0 | [planetary-social/logger-ios](https://github.com/planetary-social/logger-ios) |
| CocoaLumberjack | 3.9.1 | BSD-3-Clause | [CocoaLumberjack/CocoaLumberjack](https://github.com/CocoaLumberjack/CocoaLumberjack) |
| swift-log | 1.14.0 | Apache-2.0 | [apple/swift-log](https://github.com/apple/swift-log) |

`CocoaLumberjack` and `swift-log` are transitive dependencies. The resolved
versions above correspond to the repository's current `Package.resolved`.

## Required Acknowledgments

CryptoSwift requires the following acknowledgment:

> This product includes software developed by the "Marcin Krzyzanowski"
> (http://krzyzanowskim.com/).

Copyright notices and complete license texts are available in each dependency's
source repository and in the package checkout produced by Swift Package
Manager. Applications distributing these dependencies are responsible for
retaining the notices and satisfying the corresponding license terms.

## Adapted Source Code

Parts of MossNostrKit are adapted from the projects below. Each adapted file
starts with an "Adapted from" comment naming its upstream source. The upstream
code remains available under its MIT License; the modifications are licensed
under AGPL-3.0 together with the rest of MossNostrKit.

| Project | License | Source | Used in |
|---|---|---|---|
| nostr-sdk-ios | MIT | [nostr-sdk/nostr-sdk-ios](https://github.com/nostr-sdk/nostr-sdk-ios) | Event model, tags, NIP-04 / NIP-19 / NIP-44 / NIP-59, relay and WebSocket clients under `Sources/MossNostrKit` and `Sources/MossNostrKitRelay` |
| Bech32 | MIT | [0xDEADP00L/Bech32](https://github.com/0xDEADP00L/Bech32) | `Sources/MossNostrKit/Identifier/Bech32.swift`, via nostr-sdk-ios |

`Sources/MossNostrKit/Extensions/Data+Nostr.swift` follows nostr-sdk-ios's
`Data+Encoding.swift`, which nostr-sdk-ios copied from
[planetary-social/nos](https://github.com/planetary-social/nos); its author,
Matthew Lorentz, granted permission to redistribute it under the MIT License.

### nostr-sdk-ios

```text
MIT License

Copyright (c) 2023 Nostr SDK

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### Bech32

```text
MIT License

Copyright 2018 Evolution Group Limited

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
