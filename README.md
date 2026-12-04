# LingoBar

![LingoBar Hero](assets/hero.png)

**Ultra-lightweight native macOS menu bar translator & tone polisher.**  
Built to replace heavy 160+ MB Electron/desktop translation apps with a crisp **zero-dependency Swift** binary.

---

## Features

- **Smart Offline Language Detection:** Uses Apple's on-device `NaturalLanguage` framework to automatically switch **TR → EN** and **EN → TR**.
- **Zero-Key Quick Mode:** Works immediately out of the box — no account, no subscription, no API key required.
- **Optional Local / Custom LLM Mode:** Connect to Ollama, LM Studio, MLX, or any OpenAI-compatible endpoint for **Translate**, **Professional**, and **Concise** tone rewriting.
- **One-Click Clipboard Translate & Swap:** Paste from clipboard and translate in a single click, or press `⌘↩`.
- **Apple Silicon Native:** Lazy-created popover, 0.0% idle CPU, Turkish & English UI.

## Install

Download the latest `.dmg` from **[GitHub Releases](https://github.com/tugayoktayokay/lingobar/releases)**, drag **LingoBar.app** to **Applications**, and launch.

> If macOS Gatekeeper warns on first open, right-click → **Open** (or run `xattr -cr /Applications/LingoBar.app`).

## Build from Source

```bash
git clone https://github.com/tugayoktayokay/lingobar.git
cd lingobar
swift test
./scripts/package_app.sh
```

## License

MIT © [Tugay Oktay Okay](https://github.com/tugayoktayokay)
