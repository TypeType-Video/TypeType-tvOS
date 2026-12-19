<!-- markdownlint-disable MD033 MD041 -->

<div align="center">
  <img src="https://raw.githubusercontent.com/TypeType-Video/TypeType/main/assets/banner.svg" alt="TypeType" width="100%">
  <h1>TypeType for Apple TV</h1>
  <p>Native Apple TV client for TypeType.</p>
</div>

You want to know the current position of TypeType about AI ? Go check [this](https://github.com/TypeType-Video/TypeType/blob/dev/AI_TRANSPARENCY.md).

<div align="center">

[![MPL 2.0](https://img.shields.io/badge/license-MPL--2.0-orange.svg)](LICENSE)
[![tvOS 17+](https://img.shields.io/badge/tvOS-17%2B-000000.svg?logo=apple)](project.yml)
[![TypeType](https://img.shields.io/badge/TypeType-ecosystem-7c3aed.svg)](https://github.com/TypeType-Video/TypeType)

[User guide](https://typetype-video.github.io/Docs-TypeType/guide/) · [Download](https://github.com/TypeType-Video/TypeType-tvOS/releases) · [Report a problem](https://github.com/TypeType-Video/TypeType-tvOS/issues)

</div>

TypeType for Apple TV is the living-room client for
[TypeType](https://github.com/TypeType-Video/TypeType), a self-hosted video
platform. It runs on Apple TV with tvOS 17 or newer and plays YouTube,
BiliBili and NicoNico with a native player made for the Siri Remote, without a
WebView.

The app uses the TypeType Server selected during setup for extraction, playback
sessions, recommendations, and synchronization. Your subscriptions, history,
playlists, and settings are the same as on the web and on your phone.

## Screenshots

| Subscriptions | Search |
| --- | --- |
| ![Subscriptions feed with the channel strip](assets/screenshots/tv-subscriptions.jpg) | ![Search results for a Blender open movie](assets/screenshots/tv-search.jpg) |

| Video page | Player |
| --- | --- |
| ![Video page with its actions and related videos](assets/screenshots/tv-video.jpg) | ![The player and its controls on a BiliBili video](assets/screenshots/tv-player.jpg) |

| Channel | Settings |
| --- | --- |
| ![Channel page with its tabs](assets/screenshots/tv-channel.jpg) | ![Content settings with the search field](assets/screenshots/tv-settings.jpg) |

## Install

1. Download the IPA from the
   [Releases](https://github.com/TypeType-Video/TypeType-tvOS/releases).
2. Verify it with the matching SHA-256 file if desired.
3. The IPA is unsigned: sign it with your own Apple ID and install it on your
   Apple TV, or build and run the `TypeTypeTV` scheme from Xcode. With a free
   Apple ID, the app has to be signed again every 7 days.
4. Enter your TypeType instance address, then sign in or continue as a guest
   when supported.

> [!NOTE]
> TypeType for Apple TV is a client for
> [TypeType-Server](https://github.com/TypeType-Video/TypeType-Server). You need
> access to a compatible TypeType instance. If you want to host one, start with
> the [self-hosting guide](https://typetype-video.github.io/Docs-TypeType/self-hosting/introduction).

## Build from source

You need Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
xcodegen generate
open TypeTypeIOS.xcodeproj
```

Choose the `TypeTypeTV` scheme and an Apple TV simulator or device. The app
shares its networking, accounts, and playback core with
[TypeType iOS](https://github.com/TypeType-Video/TypeType-IOS), in the
`TypeTypeIOS` folder.

## Help and feedback

When reporting a problem, include the tvOS version, app version, TypeType
Server version, and the action that failed. **Settings > Journal > Send the
journal** sends the app's journal to your instance as a bug report.

## License

TypeType for Apple TV is licensed under the
[Mozilla Public License 2.0](LICENSE).

Copyright © 2026 Priveetee and TypeType contributors.
