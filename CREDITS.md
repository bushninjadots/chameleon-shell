# Credits

Chameleon Shell is under the [MIT licence](LICENSE). The parts below come from other people and keep their own terms.
Something missing or wrong? Please open an issue.

## Included in this repository

| What | By | Licence | Where |
|---|---|---|---|
| [ASCII Koi](https://github.com/pursurer/ascii-koi), the koi pond | pursurer | MIT | `modules/wallpaper/koi` |
| [ascii.rest](https://github.com/bas3line/ascii), text backdrops | bas3line | MIT | `modules/wallpaper/ascii` |
| [ASCIIGround](https://github.com/Eoic/ASCIIGround), text backdrops | Eoic | MIT | `modules/wallpaper/ascii` |
| [unicode-emoji-json](https://github.com/muan/unicode-emoji-json) and [emojilib](https://github.com/muan/emojilib), the emoji list | Mu-An Chiou | MIT | `modules/launcher` |
| [Familjen Grotesk](https://github.com/Familjen-Sthlm/Familjen-Grotesk), a font of the radio | The Familjen Grotesk Project Authors | SIL OFL 1.1 | `integrations/radio/systemma_fm/web` |
| [Big Shoulders Stencil](https://github.com/xotypeco/big_shoulders), a font of the radio | The Big Shoulders Project Authors | SIL OFL 1.1 | `integrations/radio/systemma_fm/web` |
| node-web-audio-api and the packages it uses, the radio's sound | their authors | BSD-3-Clause and MIT | `integrations/radio`, beside each package |

The licence texts are beside the files.

## Adapted, rewritten for this shell

These parts were written after somebody else's code. Their authors have not published a licence, or we did not note down
where the code came from, so the MIT licence of this repository should not be read as covering what is theirs. If one of
these is yours, tell us: we will credit you as you like, or take it out.

| What | After | Licence | Where |
|---|---|---|---|
| Panels that grow out of the bar, and their motion | [quickshell-dots](https://github.com/alexsh-coder/quickshell-dots) by alexsh-coder | none published | `modules/island/BarPopoutMath.js`, `BarPopoutStage.qml`, the curves in `services/Theme.qml` |
| The control centre's columns, and theme packs | [rice](https://github.com/ForeverAlkash/rice) by ForeverAlkash, a fork of prism-shell by Jack02134x | none published | `modules/bento/DashboardBoardMath.js`, `services/theme/ThemePack.js` |
| Glass that bends what is behind it | a project called liquid-glass | source not recorded | `components/GlassRefraction.qml`, `LiquidSpan.qml`, `shaders/glass-refract.frag` |
| Focus ring, key caps, tooltip, scroll bar, drop-down | a project called qmlcn | source not recorded | `components/FocusRing.qml`, `Kbd.qml`, `Chameleon{Tooltip,ScrollBar,Select}.qml` |
| The view of coding agents in the bar | herdr-notch, an app for macOS | source not recorded | `modules/herdr`, `modules/bar/HerdrModule.qml`, `services/herdr` |
| The cybergirl, the smoking figure on the desktop | an illustration whose artist we do not know | source not recorded | `modules/sleeper/cybergirl-figure.png` |

## Downloaded only when you ask for it

- **Pirate radio:** the voices of Kokoro (Apache-2.0), Moonshine (MIT) and sherpa-onnx (Apache-2.0) to hear you, and Qwen3 (Apache-2.0) with llama.cpp (MIT) to answer. More in [integrations/radio](integrations/radio/README.md).
- **Subject finder:** the small U-2-Net model, through [rembg](https://github.com/danielgatis/rembg).

## Built on

[Quickshell](https://quickshell.org/), [Qt](https://www.qt.io/), [Hyprland](https://hyprland.org/), Matugen, awww, cava, cliphist, ImageMagick and JetBrains Mono, installed by your package manager, not included here.

Online, and only when the feature is used: Open-Meteo (weather), LRCLIB (lyrics), MusicBrainz, Cover Art Archive, iTunes and Deezer (covers), Wallhaven and Pinterest (pictures), Google Translate and, if you allow it, MyMemory (translation), and Google Lens (picture search).

## Ideas

Caelestia, Noctalia, end-4's dotfiles, Ryoku, tacto, [yet-another-dynamic-island](https://github.com/psycocodes/yet-another-dynamic-island), oasis-dots, skwd-wall and [LiquidGlass](https://github.com/ALEXalesha/LiquidGlass) showed what a desktop like this can be.

The three wallpapers in `presets/wallpapers`, the radio's hosts (Blender, on MakeHuman base bodies) and the visualiser
