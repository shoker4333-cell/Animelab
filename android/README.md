# Animelab Android 1.19

Android 9+ on ARM64 or ARMv7. The universal APK includes both native libraries. The client has a local interface and separate WebViews for remote players. It needs an internet connection. Sign in on the phone to use the Anixart account. No existing Mac session is packaged.

## Building on macOS

Install OpenJDK 17, Android SDK platform 36 and build tools 36.0.0. Check the SDK paths in make.sh if your tools are elsewhere.

    ./dependencies.sh
    ./make.sh

Protect the generated signing material under ~/.android/animelab-signing. Updates need the same key. Never commit this directory. Run check.sh only with a disposable test Android emulator at emulator-5580.

## Using the app

Choose a language from the top menu and configure the opening interval and ad filter in Settings. Provider behavior varies. A player may block embedding or seeking. Ad removal does not affect ads encoded in an episode. External links open separately.

Downloads use libtorrent4j and require the app to stay open. Peers can see the device IP address and may receive uploaded pieces during transfer. Use authorized content. Export files from Downloads before uninstalling the app. Files still in app-specific storage are removed when uninstalling.

Third-party notices are in assets/licenses. The APK does not contain anime, passwords or a shared user session.
