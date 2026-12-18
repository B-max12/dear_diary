# Dear Diary — Personal Sanctuaries Theme Engine Architecture

## 1. Overview
The **Personal Sanctuaries Theme Engine** (`lib/core/theme_engine/`) allows users to switch instantaneously between **6 complete visual worlds** while preserving 100% of their local SQLite journal entries, privacy locks, Google Drive / E2EE backups, and Safina AI capabilities:

| Theme ID | Display Name | Writing Experience | Signature Surface & Dock |
|---|---|---|---|
| `classic` | **Dear Diary Classic** | Rich Vintage Notebook Editor | Original glassmorphic dock & quick shortcuts |
| `storybook` | **Storybook** | Rich Vintage Notebook Editor | Countryside Day/Night hero, overlapping gold parchment greeting, 5 illustrated mood badges, binding-ring book cards, stitched cognac leather `Write a new page` CTA |
| `typewriter` | **The Typewriter** | **Mechanical GLSL Typewriter Engine** (`TypewriterEntryScreen`) | 1940s writer's study hero, curved GLSL platen paper (`shaders/typewriter_paper.frag`), moving carriage rail, striking T-bar hammer, warm tungsten desk lamp deck, procedural 44.1kHz mechanical WAV sound |
| `jade_serenity` | **Jade Serenity** | **Animated Feather Quill / Bamboo Brush Xuan Scroll** (`CalligraphyEntryScreen`) | Song-dynasty Shan Shui ink-wash mountains, carved deep jade pill, live caret-tracking articulated Feather Quill & Bamboo Calligraphy Brush, wet Sumi ink bloom ripples, vermilion seal stamp (`印`) |
| `ethereal_glass` | **Ethereal Glass** | Rich Vintage Notebook Editor | Pearl-lavender optical glass panels (`BackdropFilter`), crystal butterfly twilight hero, iridescent borders |
| `custom` | **My World** | **My World Studio** (`MyWorldStudioScreen`) | Live preview studio: 14 bundled wallpapers + custom gallery photo, colors, Serif/Sans/Typewriter fonts, mood art packs, 5 surface materials, atmosphere toggles, safe JSON import/export |

## 2. Directory Structure
```text
lib/core/theme_engine/
  sanctuary_theme_id.dart         # Canonical IDs & living Atmosphere (Auto/Day/Night)
  my_world_config.dart            # My World Studio model + safe JSON schema
  sanctuary_theme_tokens.dart     # Day/Night color tokens, asset resolver & registry
  sanctuary_theme_provider.dart   # Riverpod providers persisted via SharedPreferences

lib/presentation/widgets/sanctuary/
  sanctuary_widgets.dart          # Reusable HeroHeader, GreetingCard, MoodSelector,
                                  # ChapterCard (binding rings), WriteButton (stitched leather),
                                  # QuotePanel, SurfaceCard

lib/presentation/screens/
  today/sanctuary_timeline_view.dart
  typewriter/typewriter_entry_screen.dart   (+ shaders/typewriter_paper.frag)
  jade/calligraphy_entry_screen.dart
  settings/my_world_studio_screen.dart
  onboarding/choose_ui_screen.dart
  gratitude/gratitude_jar_screen.dart       (+ gratitude_jar_painter.dart physics/optics)

assets/themes/
  storybook/      (headers/hero_day.webp, hero_night.webp, moods/, entry_art/, textures/, decorations/)
  typewriter/     (headers/hero_day.webp, hero_night.webp, moods/, entry_art/, textures/, decorations/)
  jade_serenity/  (headers/hero_day.webp, hero_night.webp, moods/, entry_art/, textures/, decorations/)
  ethereal_glass/ (headers/hero_day.webp, hero_night.webp, moods/, entry_art/, textures/, decorations/)
  custom/         (14 full-resolution wallpapers & 4 surface textures)
  shared/         (fallback illustrated moods & SVG utility icons)
```

## 3. Adding Future Themes
1. Add a new enum case to `SanctuaryThemeId` in `sanctuary_theme_id.dart` and `AppUiStyle` in `app_customizations.dart`.
2. Add an independent asset folder under `assets/themes/<theme_id>/` (register in `pubspec.yaml`).
3. Register its Day & Night `SanctuaryColorTokens` and `SanctuaryAssets` inside `SanctuaryThemeRegistry` (`sanctuary_theme_tokens.dart`).
4. All Timeline cards, Mood badges, Bottom Dock, and Choose UI carousel entries automatically adopt the new theme with zero duplicated business logic.
