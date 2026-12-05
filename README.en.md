<p align="center">
  <img src="AppScope/resources/base/media/app_icon.png" width="132" alt="Harmony X app icon">
</p>

<h1 align="center">Harmony Twitter</h1>

<p align="center">
  A native X client for HarmonyOS.<br>
  Built with ArkTS and the Stage model for an immersive, clean, device-native dark experience.
</p>

<p align="center"><a href="README.md">简体中文</a></p>

> **Independent version notice**: This project is an independently maintained feature version based on the last publicly released source of [haohaoai0/HarmonyX](https://github.com/haohaoai0/HarmonyX) (`v3.9.0`). It is **not** a GitHub fork of [luoxiaoxin123/Harmony-X-Plus](https://github.com/luoxiaoxin123/Harmony-X-Plus); the two share the same origin but evolve independently, and this project selectively references that project's updates. The original author now maintains the source code in a private repository. This project is not affiliated with, endorsed by, or connected to `haohaoai0` or `luoxiaoxin123`. Zero ads, zero paywall, zero membership; sponsorship is voluntary and grants no extra features.
>
> Licensed under Apache-2.0. Attribution is in [NOTICE](NOTICE); the complete change list is in [FORK_CHANGES.md](FORK_CHANGES.md).

## References and credits

This project explicitly references and reworks code/assets from the following public repositories, with original authorship retained under Apache-2.0:

- [haohaoai0/HarmonyX](https://github.com/haohaoai0/HarmonyX) — original developer `haohaoai0`; this version is a second development of the last public source baseline `v3.9.0`.
- [luoxiaoxin123/Harmony-X-Plus](https://github.com/luoxiaoxin123/Harmony-X-Plus) — same-origin community project; selected v0.2.0 icon-cleanup changes are referenced with attribution. This is not a GitHub fork.

Current independent repository: [CCHHHHD/Harmony-Twitter](https://github.com/CCHHHHD/Harmony-Twitter).

<p align="center">
  <img src="https://img.shields.io/badge/HarmonyOS-API%2026-1677FF?style=flat-square" alt="HarmonyOS API 26">
  <img src="https://img.shields.io/badge/ArkTS-Stage%20model-0B0B0D?style=flat-square" alt="ArkTS Stage model">
  <img src="https://img.shields.io/badge/License-Apache--2.0-2EA44F?style=flat-square" alt="Apache-2.0 license">
</p>

<p align="center">
  <a href="#highlights">Highlights</a> ·
  <a href="#screens">Screens</a> ·
  <a href="#changes-from-opentwit">Changes from OpenTwit</a> ·
  <a href="#project-configuration">Project configuration</a> ·
  <a href="#build">Build</a> ·
  <a href="#upstream--license">Upstream &amp; license</a> ·
  <a href="FORK_CHANGES.md">Change list</a>
</p>

---

## Highlights

| | |
|:--|:--|
| **Complete social shell** | Dual home timelines, Explore, Alerts, messages, post detail, reply composer, profile, settings, and a floating compose action. Sample content is available before sign-in. |
| **Native HarmonyOS design** | ArkUI, HarmonyOS system symbols, light/dark adaptation, and support for phones, tablets, and 2-in-1 devices. |
| **Live X capabilities when configured** | Configure the Client ID in Settings, then use OAuth 2.0 PKCE in the system browser. After sign-in, the app can use live timelines, search, posting, likes, reposts, and replies. |
| **Honest offline fallback** | When X is unavailable or API access is restricted, the interface stays usable with visible live-state feedback and local reply drafts. |

## Screens

<p align="center">
  <img src="docs/screenshots/home-dark.jpg" width="22.5%" alt="Home timeline">
  <img src="docs/screenshots/explore-dark.jpg" width="22.5%" alt="Explore search">
  <img src="docs/screenshots/alerts-dark.jpg" width="22.5%" alt="Alerts">
  <img src="docs/screenshots/messages-dark.jpg" width="22.5%" alt="Messages">
</p>

<p align="center"><sub>Home · Explore · Alerts · Messages</sub></p>

<p align="center">
  <img src="docs/screenshots/sign-in-dark.jpg" width="23%" alt="Harmony X sign-in screen">
  <img src="docs/screenshots/oauth-authorization-dark.jpg" width="23%" alt="X.com authorization screen in the system browser">
</p>

<p align="center"><sub>Harmony X sign-in · X.com authorization in the system browser</sub></p>

## Design notes

- **Actual app icon** — both the header and installed builds use the single default `AppScope/resources/base/media/app_icon.png`; no alternate icons are provided.
- **System-first design** — HarmonyOS Sans and system `SymbolGlyph` icons are used throughout. Colors are defined in resources rather than hard-coded in pages.
- **Adaptive layout** — the Stage model organizes interface and state for phones, tablets, and 2-in-1 devices.

## Changes from OpenTwit

Harmony X is more than a reskin. It is an API 26-oriented HarmonyOS adaptation of OpenTwit with the following project-level changes:

- **Immersive HDS tab bar** — replaces the conventional bottom navigation with `HdsTabs`, adaptive immersive material, and bound scrollers for the five primary pages.
- **Immersive HDS title bar** — uses `HdsNavigation` with an immersive gradient-blur title treatment; the avatar and brand mark are part of the navigation content.
- **Intelligent compose action** — the full-page draggable HDS compose button listens for holding-hand changes where supported, remembers the most recent usable side otherwise, and avoids both safe areas and the tab bar.
- **Point-light interaction** — pressing or dragging activates HDS point lighting to illuminate component borders and content. The compose action scales while dragging for clear tactile feedback.
- **Fullscreen and safe-area handling** — `EntryAbility` enables layout fullscreen and observes system and navigation-indicator avoid areas, keeping immersive content usable around cutouts, rounded corners, and gesture regions.
- **Chinese localization** — product names, interface copy, and status messages are localized in `zh_CN`, with matching English resources and a Chinese base resource set.
- **Harmony X identity and sign-in** — new package identity, layered app icon, system-browser OAuth callback flow, dark visual system, and project documentation.

## Project configuration

| Setting | Current value |
|:--|:--|
| Application | `Harmony Twitter` · `com.harmony.twitter` · version `1.0.0` (`versionCode` 50; second development of HarmonyX v3.9.0) |
| Module | `entry` · Stage model · `modelVersion` 5.0.0 |
| SDK profile | No explicit compile SDK (uses the installed DevEco SDK) · compatible SDK `6.0.2 (API 22)` · target SDK `26.0.0` |
| Devices | `phone`, `tablet`, `2in1` · fullscreen `EntryAbility` |
| Permissions | `ohos.permission.INTERNET` (network), `ohos.permission.DETECT_GESTURE` (grip-hand posture), `ohos.permission.VIBRATE` (haptics), `ohos.permission.GET_NETWORK_INFO` (online state), `ohos.permission.GET_DONOTDISTURB_STATE` (silent under Do Not Disturb), `ohos.permission.KEEP_BACKGROUND_RUNNING` (background read-aloud), `ohos.permission.MICROPHONE` (voice input in Grok web and messages) |
| Build tools | Hvigor `6.26.4` · `@ohos/hvigor-ohos-plugin` `6.26.4` · `@ohos/hypium` `1.0.19` (development dependency) |

## Build

Install HarmonyOS Command Line Tools (or DevEco Studio) and JDK 17, then add this npm configuration:

```ini
@ohos:registry=https://repo.harmonyos.com/npm/
```

```bash
devecocli build
```

Output:

```text
entry/build/default/outputs/default/entry-default-unsigned.hap
```

`build-profile.json5` is a local DevEco signing configuration and is not committed to this repository. Create it and configure certificates, profiles, and passwords only in your local DevEco Studio environment; never commit it. `local.properties` contains only local SDK paths and is likewise excluded by `.gitignore`.

## Enable X sign-in

Tap **Continue with X** on the sign-in screen: the app opens x.com in the built-in Web component, captures the cookie session, and returns without any developer configuration.

The legacy OAuth 2.0 path needs a self-registered X application:

1. Create an application at [developer.x.com](https://developer.x.com/).
2. Enable **OAuth 2.0**, choose **Native App**, and set the callback URI to `harmonyx://callback`.

The app no longer exposes a Client ID field in Settings (`OAuthConfigStore` only reads the on-device preference it used to write), so this path is unavailable by default; **Continue with X** remains the working sign-in route.

Harmony X uses PKCE and does not require a Client Secret. Tapping **Continue with X** launches the system browser through `ohos.want.action.viewData`; the X.com permission page shown above is rendered and managed by X, not imitated by the app. Some X endpoints require paid API access; the app reports that state and continues to show sample content.

## Upstream & license

Provenance of this project:

1. [Abhi-Flex1/OpenTwit](https://github.com/Abhi-Flex1/OpenTwit) — Apache-2.0
2. [haohaoai0/HarmonyX](https://github.com/haohaoai0/HarmonyX) — last public source version `v3.9.0`; the upstream repository now publishes installation packages, release notes and documentation only, with source code maintained privately
3. [luoxiaoxin123/Harmony-X-Plus](https://github.com/luoxiaoxin123/Harmony-X-Plus) — same-origin community project that removes ads, pop-ups and payment-inducement content; this repository is maintained independently and only selectively references its updates, without a GitHub fork relationship

This repository retains the Apache-2.0 license and applicable upstream attribution. All additions and modifications are marked in accordance with Section 4 of the license; see [NOTICE](NOTICE) and [FORK_CHANGES.md](FORK_CHANGES.md).

This repository does not auto-sync with any of the above projects. When a specific change from `Harmony-X-Plus` is referenced, its source commit is recorded in [section 9 of FORK_CHANGES.md](FORK_CHANGES.md#9-借鉴记录).

This project is not affiliated with, endorsed by, or connected to `haohaoai0` or `luoxiaoxin123`. The names "Harmony X / Harmony Twitter" are used only to identify the origin and identity of the project, not to imply authorization or recommendation by the original author.

Licensed under [Apache-2.0](LICENSE).
