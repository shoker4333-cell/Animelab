# Animelab for macOS

An unofficial SwiftUI desktop client for Anixart on Apple silicon. Requires macOS 14 or later. No Android emulator is needed.

[Download Animelab 1.7 for Apple silicon](https://github.com/shoker4333-cell/Animelab/releases/download/v1.7/Animelab-1.7-macOS-arm64.zip)

Unzip and move Animelab.app to Applications. The build is ad hoc signed and has no Apple notarization. macOS may block it. You can also build from the source below.

## Language

Use the globe in the top bar. The selection persists across launches. Titles, descriptions, comments and embedded players keep their source language.

- O‘zbekcha — Tilni yuqoridagi globus belgisidan tanlang. Profil statistikasi ostida ko‘rish tarixi chiqadi.
- English — Choose your language using the globe. Viewing history appears below profile statistics.
- Русский — Выберите язык с помощью значка глобуса. История просмотра находится под статистикой профиля.

## Features

- Search, schedule, ongoing Top 20, seasonal and annual filters, Anime Trending archive
- Franchise timeline, screenshot gallery, trailers and rating distribution
- Synced profile, collections and viewing history, plus local lists
- WebKit playback with manual opening skip where supported by the player

## Privacy and compatibility

Anixart and Anime Trending are external services. This project is independent of them. Availability depends on the services, region and individual media providers. The app contains no bundled anime or shared accounts.

You can browse as a guest. Sign-in uses Anixart QR approval on your phone or credentials sent over HTTPS to api-s.anixsekai.com. The app stores the session in macOS Keychain. Local preferences and lists use UserDefaults. Signed-in playback can update account history. Ratings are submitted only after confirmation.

## Build and test

Use a recent Swift toolchain with the macOS SDK on an Apple silicon Mac.

```sh
./build.sh
open build/Animelab.app
./testFeatures.sh --offline
./testFeatures.sh --release-test
```

The offline test uses a mock account. The release test requests public metadata and decodes screenshots from the live service. It does not submit votes.
