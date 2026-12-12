# QadaPath: Qada Manager

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Offline GPS time zones

GPS coordinates are mapped to an IANA time zone using bundled timezone
boundaries, so prayer schedules do not depend on the device's configured time
zone or a network lookup. GPS fixes must be recent and accurate; if a suitable
fix or a matching time zone is unavailable, choose a city manually.

Required attribution for the bundled boundary data:

> Time zone boundary data © OpenStreetMap contributors, available under the
> Open Database License (ODbL). Boundaries built by Timezone Boundary Builder
> (https://github.com/evansiroky/timezone-boundary-builder).

The boundary data is licensed under ODbL 1.0:
https://opendatacommons.org/licenses/odbl/1-0/

## Android release signing

Create an upload keystore and keep it private:

```shell
keytool -genkey -v -keystore android/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Create `android/key.properties` with the prompted passwords and alias:

```properties
storePassword=<store-password>
keyPassword=<key-password>
keyAlias=upload
storeFile=upload-keystore.jks
```

Both signing files are ignored by Git. Never commit or share the keystore or
its passwords. Build the Play upload bundle with
`flutter build appbundle --release`.
