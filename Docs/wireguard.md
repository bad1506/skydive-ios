# Use the WireGuard app instead of the embedded tunnel

The embedded tunnel needs the Network Extensions capability, which free Apple
accounts cannot sign. This build option leaves the extension out. The
[WireGuard app](https://apps.apple.com/app/wireguard/id1441195209) provides the
VPN and Skydive hosts its only peer, a relay bound to `127.0.0.1:51821`. The
default build is unchanged.

## Build

Follow [Build for iPhone](../README.md#build-for-iphone) with your personal team
in `Config/Local.xcconfig` and run `bash Scripts/build-macos.sh` once to prepare
the dependencies. Then generate the project without the extension:

```sh
xcodegen generate --spec project-wireguard.yml
open SkydiveWireGuard.xcodeproj
```

Apps signed by a free account expire after seven days.

## Connect

1. In Skydive, open **Settings → Phone control** and tap **Export to WireGuard**.
   If WireGuard isn’t offered, save the file and import it from WireGuard.
2. Turn on the Skydive tunnel in WireGuard. It replaces any other active VPN.
3. Return to Skydive and continue with pairing.

The profile contains a private key generated on the phone. Don’t share it, and
delete any saved copy after importing it. It routes only `10.7.0.1/32`. WireGuard
can show the tunnel as active while Skydive is closed, but nothing passes through
it until Skydive runs again.

## Relay

`WireGuardRelay` in `CellUseTunnel` implements the responder half of the protocol
with CryptoKit, plus BLAKE2s. It accepts one known peer, rejects replays, reflects
TCP and UDP packets for the configured addresses and discards everything else.
`bash Scripts/test-wireguard.sh` checks it against
[boringtun](https://github.com/cloudflare/boringtun), which is used only by that test.

The diagnostic build uses UDP port 51821 to avoid the SideStore relay on 51820. After upgrading, export the new Skydive configuration and replace the old WireGuard tunnel; do not share the private key.

## Diagnostic improvements

Inspired by the error categorization and usage distinction in [Freefall](https://github.com/colonelpanic8/freefall) (`src/protocol.rs`, `src/usage.rs`). Implemented independently in Swift; no Freefall code copied. HTTP 403, rate limits, authentication, browser verification and service errors are differentiated. The app does not retry or bypass an access denial. Only safe request IDs from headers may appear in the error message, and persisted diagnostics retain only status/category. General account usage is not evidence of live-session access.
