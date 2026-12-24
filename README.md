# Animelab 1.19

Unofficial Anixart client for Apple silicon Macs, iPhone, iPad and Android. Interface languages include Uzbek, English and Russian.

[Release and SHA-256 checksums](https://github.com/shoker4333-cell/Animelab/releases/tag/v1.19)

| Platform | Download | Requirements |
| --- | --- | --- |
| Mac | [Apple silicon ZIP](https://github.com/shoker4333-cell/Animelab/releases/download/v1.19/Animelab-1.19-macOS-arm64.zip) | macOS 14 or later |
| iPhone and iPad | [Xcode source](https://github.com/shoker4333-cell/Animelab/archive/refs/tags/v1.19.zip) · [Unsigned IPA](https://github.com/shoker4333-cell/Animelab/releases/download/v1.19/Animelab-1.19-iOS-unsigned.ipa) | iOS or iPadOS 17 or later, signing required |
| Android | [APK](https://github.com/shoker4333-cell/Animelab/releases/download/v1.19/Animelab-1.19-Android.apk) · [Build instructions](android/README.md) | Android 9 or later, ARM |

## iPhone and iPad

The IPA is unsigned. It cannot be installed directly by tapping it. No App Store or TestFlight distribution is included.

1. Download the full source archive and open `Animelab.xcodeproj` in Xcode on a Mac.
2. Select the Animelab target. For a physical device, use Signing & Capabilities, select your team and set a unique bundle identifier.
3. Choose the connected iPhone or iPad as the destination and press Run. For simulator testing, choose an iOS simulator instead.

Use the sliders button to filter by year, season, format, status, studio and dubbing team. Settings includes language and sign-out. The QR option requires approval in Anixart. Comments and replies go to the public discussion for that release. Mark spoilers before sending.

## Apple features

- Recently added and Donghua shelves, schedule, history, collections and profile.
- Seasonal Anime Trending charts, latest weekly chart and indexed 2026 weeks. Some titles use a name search when a verified Anixart match is unavailable.
- Offline under Schedule supports compatible HD videos with audio. Episode downloads require permitted direct MP4, MOV or M4V sources. Embedded players can remain online only. iOS does not include the desktop P2P client or Jam Club and AniDUB search.
- iOS has been tested in the simulator. Physical device playback, live posting and full transfers remain unverified.

## Mac

1. Download the [Apple silicon ZIP](https://github.com/shoker4333-cell/Animelab/releases/download/v1.19/Animelab-1.19-macOS-arm64.zip) from the project release.
2. Extract the ZIP in Finder, move **Animelab.app** to **Applications**, and double-click it.
3. The build is ad hoc signed and has no Apple notarization. If macOS blocks it and you trust the downloaded file, open **System Settings → Privacy & Security → Open Anyway**. You can also build from source below. [Apple Support](https://support.apple.com/en-us/102445)

## Android

1. On your phone, download the [Animelab APK](https://github.com/shoker4333-cell/Animelab/releases/download/v1.19/Animelab-1.19-Android.apk) from the project release.
2. Open the APK from Downloads and tap **Install**. If Android asks, enable **Allow from this source** for the browser or file manager you used, then return to the installer. You can switch the permission off afterward. [Android Help](https://support.google.com/android/answer/9457058)

## Mac language

Use the globe in the top bar. The selection persists across launches. Titles, descriptions, comments and embedded players keep their source language.

- O‘zbekcha — Tilni yuqoridagi globus belgisidan tanlang. Profil statistikasi ostida ko‘rish tarixi chiqadi.
- English — Choose your language using the globe. Viewing history appears below profile statistics.
- Русский — Выберите язык с помощью значка глобуса. История просмотра находится под статистикой профиля.

## Mac features

- Search, schedule, ongoing Top 20, seasonal and annual filters, Anime Trending archive
- Franchise timeline, screenshot gallery, trailers and rating distribution
- Synced profile, collections and viewing history, plus local lists
- WebKit playback with manual opening skip where supported by the player

## Mac sources

Torrent searches RuTor, Nyaa and NNM-Club for HD releases listing Дубляжная. Releases can contain multiple audio tracks. Under Episodes → Variants, choose Jam Club or AniDUB to search by title. Check the release and season before saving. Jam Club uses its own player and translation menu. Use Saved · + to attach HTTPS links, magnet links or local torrent files to a title. External variants stay on this Mac and do not update Anixart history.

For magnet downloads, install aria2 with `brew install aria2`. The app looks for aria2c in /opt/homebrew/bin and /usr/local/bin. Select Magnet, then choose a folder to start. The download indicator opens progress and stop controls. Only one transfer runs at a time. Keep the app open. Peers can see your IP address and receive file pieces during transfer. Use only content you have permission to download.

The optional WebKit filter blocks known ad endpoints and clicks visible, explicitly labelled skip-ad buttons. It does not remove ads encoded into an episode. Switch it off in player settings if a source fails to load.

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
./testFeatures.sh --variants
./testAds.sh
```

The offline test uses a mock account. The release test requests public metadata and decodes screenshots from the live service. It does not submit votes.
