<div align="center">
  <img src="Telegram-Mac/Assets.xcassets/AppIcon.appiconset/Logo_1024.png" width="128" height="128" alt="Nagram app icon">
  <h2 align="center">Nagram for macOS</h2>
</div>

Nagram for macOS is an independent native Telegram client for macOS, based on
[Telegram for macOS](https://github.com/TelegramMessenger/telegram-macos),
porting [Nagram Desktop](https://github.com/NextAlone/Nagram-qt) features to the
native macOS interface.

- [Mac App Store](https://apps.apple.com/app/id6781000861) (universal purchase with Nagram for iOS)
- [GitHub Releases](https://github.com/NextAlone/Nagram-macOS/releases)
- [Feature porting status](docs/nagram/macos-port.md) · [Hooks map](docs/nagram/macos-hooks.md)
- [Brand assets and application identity](BRANDING.md)
- [Issue tracker](https://github.com/NextAlone/Nagram-macOS/issues)

## Highlights

- **Interface & Chat List**: bubble/avatar/search corner radius (including square corners), widened text bubbles, custom theme/wallpaper overrides, Saved Messages and Archive entries in the folder list, hide stories/ads/Premium prompts, quiet hours, and notification delay.
- **Messages & Reading**: timestamps with seconds, message IDs, exact view/reply/forward counts, hide reactions and effects, show spoilers directly, CJK-Latin spacing, and Simplified/Traditional Chinese conversion.
- **Composer & Message Menu**: customizable compose buttons, quick replies, disable auto-Markdown, repeat / repeat without quote / forward without quote (including multi-select), message details, local hide, copy as Markdown, and per-item menu visibility.
- **Media, Privacy & Rules**: sticker/GIF size and auto-play controls, sticker pack catalog export/import, hide phone number, presentation mode, show ID/DC on profiles, local peer nicknames, force-copy protected content, regex message filtering, and keyword alerts.
- **Translation & Sync**: custom translation and summary providers (OpenAI-compatible, Anthropic, DeepL, DeepLX, Google, Microsoft, Yandex) including Instant View translation, plus configuration export/import and Saved Messages cloud backup compatible with Nagram Desktop.

## How to Build

Full build prerequisites and troubleshooting are documented in [INSTALL.md](INSTALL.md).

1. Install Xcode 16 or newer, Homebrew, and a Rust toolchain (`rustup`). On Xcode 27, apply the local build adjustments first (see [XCODE27.md](XCODE27.md)):
   ```sh
   bash scripts/xcode27.sh apply
   ```
2. Clone with submodules:
   ```sh
   git clone --recurse-submodules https://github.com/NextAlone/Nagram-macOS.git
   ```
3. Provide your own Telegram API credentials in `Telegram-Mac/Nagram.local.xcconfig` (gitignored):
   ```text
   NAGRAM_API_ID = <your api_id>
   NAGRAM_API_HASH = <your api_hash>
   ```
4. Prepare build dependencies and build the native frameworks once:
   ```sh
   sh scripts/setup_build_env.sh --build
   ```
5. Open `Telegram-Mac.xcworkspace` in Xcode and build the `Telegram` scheme.

## License & Branding

- Source code retains the upstream [GNU General Public License v2.0](LICENSE) and upstream copyright notices.
- The Nagram name and project identity are controlled by NextAlone. Nagram icon artwork is Copyright © MaitungTM. All rights reserved. See [BRANDING.md](BRANDING.md) before redistributing forks or third-party builds.
