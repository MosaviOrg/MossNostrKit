# MossNostrKit Example

This iOS app demonstrates a small MossNostrKit Relay publishing flow:

- enter and connect to any `ws://` or `wss://` Relay, including a Relay running
  locally on the Mac;
- enter an `nsec` or 64-character hexadecimal private key;
- create, verify, and publish a signed kind 1 text-note event;
- display connection state and the Relay `OK` response.

The private key is held only in memory, cleared from the input field when the
connection starts, and never sent to the Relay. This Example is for development
and integration testing; production apps should store keys in OS-backed secure
storage.

Open `MossNostrKitExample.xcodeproj`, select the `MossNostrKitExample` scheme,
and run it on an iOS 15 or later simulator.

The Example disables App Transport Security restrictions so it can connect to
plain-text `ws://` endpoints. This is intentionally broad for development and
must not be copied into a production app. In the iOS Simulator, use
`ws://127.0.0.1:<port>` or `ws://localhost:<port>` for a Relay running on the
Mac. On a physical device, use the Mac's LAN IP address and ensure the Relay is
listening on that interface.

The Xcode project is generated from `project.yml`. After changing the project
definition, regenerate it with:

```bash
cd Example
xcodegen generate
```

Run the Example unit tests with:

```bash
xcodebuild \
  -project MossNostrKitExample.xcodeproj \
  -scheme MossNostrKitExample \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  test
```

The tests cover Relay URL validation, hexadecimal and `nsec` private-key
parsing, and signed kind 1 event creation and verification. They do not connect
to a live Relay.
