# Dear Diary — Complete Screen & Button Visual Specification (AI Image Generation Master Guide)

> **Purpose:** This document describes **every single screen, layout region, card, icon, and button** in **Dear Diary** with exact visual rules so you can paste any screen section into an AI image generator (Nano Banana / Gemini Image, Midjourney, DALL-E, Ideogram, Flux) and get a pixel-faithful, consistent mockup that looks **identical** to the real app.

---

## 0. STRICT AI IMAGE GENERATION INSTRUCTIONS (ALWAYS PASTE THIS FIRST)

Copy and paste the block below at the **very top** of every image generation prompt before pasting a specific screen description:

```text
STRICT UI GENERATION RULES — DO NOT VIOLATE:
1. OUTPUT FORMAT: High-resolution, crisp, flat-front mobile app UI screenshot of "Dear Diary" (aspect ratio 9:19.5, 1080x2340px, modern bezel-less Android smartphone screen). NO angled 3D phone mockup, NO hands holding a phone, NO desk background, NO watermark, NO blur.
2. DESIGN SYSTEM: Material 3 + Warm Vintage Manuscript aesthetic + subtle 3D Frosted Glassmorphism. Clean, calm, spacious padding (16px–20px horizontal margins), rounded corners (14px–22px), razor-sharp vector icons and crisp typography.
3. EXACT COLOR PALETTE (choose ONE mode per image and stay 100% faithful):
   - DARK MODE (Default — Midnight Noir / Dark Parchment):
     * Background Scaffold: #0B0F17 (deep obsidian-charcoal) or #1C1917 (warm dark parchment)
     * Elevated Card Surface: #131B29 or #292524 with 1px subtle border rgba(255,255,255,0.10)
     * Primary Accent: Warm Rose-Gold / Amber (#D97706 or #E8A0BF) or Soft Indigo (#818CF8)
     * Primary Text: #F8FAFC (crisp off-white)
     * Secondary Text: #A8A29E (warm muted gray)
   - LIGHT MODE (Antique Leather Parchment):
     * Background Scaffold: #FDFBF7 (warm cream parchment)
     * Elevated Card Surface: #F7F3E9 with 1px border #E6DEC9
     * Primary Accent: #8B4513 (cognac leather) with #D4AF37 (gold foil accents)
     * Primary Text: #2D241E (deep espresso ink)
     * Secondary Text: #6B5E54 (muted sepia)
4. TYPOGRAPHY:
   - Screen Titles, Headings & Dates: Classic refined Serif font (Georgia / Playfair Display, SemiBold–Bold).
   - Body Text, Subtitles, Chips & Buttons: Clean geometric Sans-Serif font (Inter / Roboto).
   - ZERO GIBBERISH TEXT: Render EVERY label, title, and button text EXACTLY as spelled in the prompt. Never invent extra buttons, badges, or random text.
5. ICON STYLE:
   - App Bar icons, Side Shortcut icons, Settings icons, and Bottom Dock icons are charming, clean minimalist illustrated icons seated inside uniform crisp WHITE circular badges (#FFFFFF, soft drop shadow).
6. FLOATING 3D GLASSMORPHIC BOTTOM DOCK (present on main tab screens):
   - Compact floating pill dock centered at the bottom with 12px side margins, 8px bottom margin, 22px corner radius, subtle translucent gradient surface (#28231E to #191613 in Dark Mode; #FFFCF7 to #F3EAD9 in Light Mode), 1px top highlight border, soft elevation shadow.
   - Contains EXACTLY 4 evenly spaced tabs left-to-right:
     [1] "Timeline" (book/diary circular white icon)
     [2] "Calendar" (calendar circular white icon)
     [3] "Safina" (sparkle/AI star circular white icon)
     [4] "More" (4-dot/menu circular white icon)
   - Active tab has a soft translucent pill highlight behind its icon and label.
7. TOP STATUS BAR: Minimal clean Android status bar (time on left e.g. "9:41", signal/Wi-Fi/battery icons on right).
```

---

## 1. CORE NAVIGATION & HOME SCREENS

### 1.1 Splash Screen (`/splash`)
- **Canvas:** Full-bleed solid background (`#1C1917` Dark / `#FDFBF7` Light) with subtle vintage paper grain.
- **Center Focal Element:** Rounded-square app logo (`96x96px`, `24px` radius) showing a botanical gold-foil floral diary emblem on a deep velvet tile, surrounded by a gentle golden halo glow.
- **Text Below Logo:**
  - Title (Serif Bold, `28sp`): `Dear Diary`
  - Subtitle (Sans-serif, muted, `13sp`): `Your Private Vintage Journal`
- **Bottom:** Thin subtle loading indicator pill. No buttons.

---

### 1.2 App Lock Screen (`/lock`)
- **Top Center:** Small circular lock/shield badge (`56x56px`), Serif title `Unlock Dear Diary`, subtitle `Enter your PIN or use biometrics`.
- **PIN Dots Row:** 4 or 6 circular dot indicators (filled with primary accent as digits are entered, outlined when empty).
- **Numeric Keypad (3×4 Grid):**
  - Rows 1–3: Circular glassmorphic buttons `1`, `2`, `3`, `4`, `5`, `6`, `7`, `8`, `9` (`68x68px` each).
  - Row 4:
    - Left button: **Fingerprint / Face ID icon button** (triggers biometric unlock).
    - Center button: `0`.
    - Right button: **Backspace icon button** (`⌫`).
- **Bottom Link:** Subtle text button `Forgot PIN?` (opens recovery flow).

---

### 1.3 Home / Today Timeline Screen (`/today`) — FLAGSHIP SCREEN
- **Top App Bar (Left to Right):**
  1. **Left:** Rounded-square mini App Icon (`28x28px`, `8px` radius) + Serif title `Dear Diary` (or `Timeline` / custom journal name).
  2. **Right Action Buttons (compact row):**
     - **Floating Music Pill** (only visible when ambient sound is playing — small pill with waveform + track name).
     - **Relaxing Sounds Button:** Circular white icon badge (`28x28px`) with musical notes icon.
     - **Search Button:** Circular white icon badge (`28x28px`) with magnifying glass icon.
     - **Streak Flame Badge:** Warm amber-tinted translucent pill showing `🔥 7` (orange flame icon + bold streak number).
     - **Settings Button:** Circular white icon badge (`28x28px`) with gear/sliders icon.
- **Main Scrollable Body (20px horizontal padding):**
  1. **Simple Clean Greeting Header (NO photo banner behind it):**
     - Line 1 (Serif Bold, `24sp`): `Good Morning, Awab` (or `Good Evening, Awab`).
     - Line 2 (Muted Sans-serif, `12sp`): `Monday, 30 November 2026`.
  2. **On This Day Memory Card (optional when past-year memories exist):**
     - Frosted vintage card (`16px` radius) with small clock/sparkle label `ON THIS DAY · 1 YEAR AGO`, entry title, 2-line excerpt, and mood emoji badge.
  3. **Section Label:** Uppercase tracking-wide label `TODAY'S ENTRIES` (`12sp`, bold).
  4. **Today's Entry Cards (vertical list, `10px` gap):**
     - Each **Entry Card** (`16px` radius, subtle tinted left accent stripe, dark/parchment card surface, thin border):
       - Left: Mood emoji icon (`32x32px`) or notebook icon.
       - Center: Serif entry title (e.g., `Morning Coffee & Quiet Thoughts`), subtitle metadata `8:15 AM · 142 words`, optional 2-line preview text, optional Category pill chip (e.g. `Reflection`), optional photo thumbnail strip, optional tiny location pin & wax seal badge.
  5. **Empty State Card (shown ONLY when 0 entries exist today):**
     - Translucent glassmorphic card centered with illustrated open journal icon, text `No memories yet. Every great story starts with one page.`, and two side-by-side rounded buttons (`14px` radius):
       - Primary Filled Button: `[Quill Icon] Write Today's Entry`
       - Tonal Button: `[Book Icon] Browse Templates`
- **Floating Left-Side Vertical Quick-Shortcut Stack (positioned bottom-left, `14px` from left edge, `16px` above bottom dock):**
  - 4 to 5 uniform **circular white icon buttons** (`42x42px`, crisp `#FFFFFF` fill, subtle border & shadow, stacked vertically with `10px` gap):
    1. **Gratitude Jar** (jar icon)
    2. **Time Capsules** (hourglass/capsule icon)
    3. **AI Insights** (sparkle/eye insight icon)
    4. **Visited Map / Footsteps** (map pin icon)
- **Floating Bottom-Right Write FAB (positioned bottom-right, `16px` from right edge, above bottom dock):**
  - **Perfectly ROUND circular button** (`58x58px` circle — **NO text, NO "Write" label, icon ONLY**).
  - Pure white `#FFFFFF` circular fill, `2.2px` colored primary accent border, soft colored glow shadow, centered fountain-pen / quill icon (`40x40px`).
- **Batch Selection Bottom Bar (replaces Bottom Dock ONLY when long-pressing an entry):**
  - Left: `✕` Close button + `2 selected` label.
  - Right: Outlined `Set Category` tag icon button + red outlined `Move to Trash` trash icon button.
- **Bottom:** Standard **Compact 3D Glassmorphic Bottom Dock** with `Timeline` active.

---

### 1.4 Categorized "More" Journal Library Sheet (Modal Bottom Sheet)
- **Container:** Draggable frosted glassmorphic bottom sheet (`28px` top corners, `18px` backdrop blur, semi-transparent `#201B17` Dark / `#FAF7F0` Light surface, thin light top border).
- **Top Center:** Small pill drag handle (`42x4px`).
- **Header Row:** Serif Bold title `Journal Library` on left + subtle circular `✕` close button on right.
- **Search Bar:** Full-width rounded search field (`14px` radius) with magnifying glass icon and placeholder `Find a page`.
- **Main View — 4 Compact Category Cards (2×2 grid or compact stacked cards, NO long messy flat list):**
  1. **Journal & Memories** (circular white journal icon + subtitle `9 pages` + chevron `>`): drills into `Diary`, `Templates`, `Voice Journal`, `Dream Journal`, `Archival Timeline`, `Photos`, `Audio`, `Videos`, `World Map & Footsteps`.
  2. **Insights & Rituals** (circular white chart/ritual icon + subtitle `11 pages` + chevron `>`): drills into `Insights`, `Statistics`, `Mood Intelligence`, `Emotion Arc`, `Time Mirror`, `Life Correlator`, `Diary Wrapped`, `Sunday Summary`, `Daily Rituals`, `Routine`, `Reflect`.
  3. **Keepsakes** (circular white keepsake icon + subtitle `5 pages` + chevron `>`): drills into `Gratitude Jar`, `Time Capsules`, `Letter to God`, `Wax Seal Carver`, `Circle of Trust`.
  4. **Tools & Privacy** (circular white tools icon + subtitle `6 pages` + chevron `>`): drills into `Remind`, `Contacts`, `Bank Vault`, `Categories & Moods`, `Settings`, `Features Guide`.
- **Drilled-In Category View:** Shows `← Back` header with category title, followed by clean list tiles each having a circular white icon badge on the left and page name in Serif/Sans-serif.

---

## 2. WRITING, DIARY & MEDIA SCREENS

### 2.1 Entry Editor Screen (`/diary/new` & `/diary/entry/:id`) — FLAGSHIP SCREEN
- **Top App Bar (Left to Right):**
  - Left: `←` Back arrow button.
  - Center/Right Action Icons:
    - **Ambient Sound Pill** (small musical note pill to toggle relaxing background audio while writing).
    - **Templates Icon** (opens 31 writing templates sheet).
    - **Notebook Paper Settings Icon** (book/page icon — opens paper style, ink color, line spacing sheet).
    - **Wax Seal Stamp Icon** (ribbon/seal icon — stamps the entry with a 3D wax seal).
    - **Location Pin Icon** (tags GPS or map location).
    - **More Overflow Menu (`⋮`)**: `Collapse/Expand Header`, `Export Entry`, `Move to Trash`.
- **Collapsible Metadata Header (below App Bar):**
  - Row 1: Tappable **Date & Time pill** (`Mon, Nov 30 · 9:41 AM`), **Mood selector chip** (emoji + mood name e.g. `😊 Peaceful`), **Category selector chip** (tag icon + `Personal`).
  - Row 2 (if pinned): Compact **Location Pill** (`📍 Lahore, Pakistan`) and **3D Wax Seal Badge** on the right corner.
- **Vintage Notebook Paper Canvas (Full Main Area):**
  - Subtle warm lined/ruled, dotted, or blank vintage paper texture with a thin vertical margin line (`44px` from left).
  - **Title Input** (large Serif Bold, `22sp`, placeholder `Title your memory...`).
  - **Rich Text Body** (flowing serif/handwriting typography with inline rich embeds):
    - **Inline Photo Embed:** Rounded polaroid-style photo frame with caption & tap-to-zoom.
    - **Inline Voice Note Embed:** Compact audio player card with play button, waveform bars, and duration (`01:24`).
    - **Inline Video / Document Embed:** Preview card with play/file icon and filename.
    - **Inline Lock Chip:** Redacted frosted pill `🔒 Tap to unlock private note`.
- **Bottom Floating Rich-Text & Media Toolbar (horizontally scrollable bar above keyboard):**
  - Text formatting buttons: `B` (Bold), `I` (Italic), `U` (Underline), `S` (Strikethrough), `H` (Heading), `“` (Quote), `☑` (Checklist), `•` (Bullet List), `1.` (Numbered List), Text Color, Highlight Color, `LTR/RTL` direction toggle.
  - Media & Privacy insert buttons: **Photo Gallery/Camera**, **Voice Recorder Mic**, **Video**, **Attach Document**, **Insert Inline Lock**.

---

### 2.2 Diary List Screen (`/diary`)
- **Top App Bar:** Serif title `Diary`, action icons: **Search**, **Filter/Sort**, **List Style Toggle** (Compact / Comfortable / Card).
- **Horizontal Filter Chip Strip:** `All`, `★ Favorites`, `Mood ▾`, `Category ▾`, `With Photos`.
- **Body:** Chronological list grouped by Month headers (`NOVEMBER 2026`), displaying styled **Entry Cards** with mood icon, serif title, timestamp, word count, snippet, category pill, and media preview thumbnails.
- **Bottom-Right:** Round white **Write FAB** (quill icon only).

---

### 2.3 Writing Templates Screen (`/templates`)
- **Top App Bar:** Serif title `Writing Templates`, **Search** icon.
- **Category Filter Chips (horizontal scroll):** `All (31)`, `Daily`, `Gratitude`, `Reflection`, `Mental Health`, `Creativity`, `Goals`, `Travel`.
- **Body (2-Column Grid of Template Cards):**
  - Each card (`16px` radius) has a soft pastel/vintage header tint, template emoji/icon, bold Serif title (e.g. `Morning Pages`, `Evening Unwind`, `5-Minute Gratitude`, `CBT Thought Record`, `Letter to Future Self`), 2-line prompt preview, and subtle `Use` pill.
- **Bottom-Right FAB:** `+ Custom Template` button.

---

### 2.4 Calendar Screen (`/calendar`)
- **Top App Bar:** Serif title `Calendar`, right action button: **Google Calendar Sync** icon.
- **Month Navigation Header:** `<` Previous Month icon button | Centered Serif `November 2026` | `>` Next Month icon button, with a centered `Today` text button right beneath.
- **Weekday Row:** `Mon`, `Tue`, `Wed`, `Thu`, `Fri`, `Sat`, `Sun` in small muted uppercase labels.
- **7-Column Day Grid:**
  - Square rounded day cells (`10px` radius).
  - Days with entries show a **mood emoji or colored mood dot** inside the cell; Today has a bold accent ring; Selected day has a solid primary accent fill.
- **Selected Day Section (below grid):**
  - Header showing selected date (`Monday, 30 November`) + `+ Write` tonal button.
  - List of that day's Entry Cards (or calm empty prompt `No entries on this day`).
- **Bottom:** Standard **Compact 3D Glassmorphic Bottom Dock** with `Calendar` active.

---

### 2.5 Voice Journal Screen (`/voice-journal`)
- **Top App Bar:** `←` Back + Serif title `Voice Journal` + `Library` icon.
- **Center Canvas:**
  - Large animated **live audio waveform visualizer** (vertical glowing amber/rose bars).
  - Large monospace timer `00:42`.
  - Live transcript / quick notes card below.
- **Bottom Recording Controls Row:**
  - Left: **Discard (`✕`)** circular button.
  - Center: Large (`72x72px`) glowing circular **Record / Pause Mic Button** (red/crimson pulse when recording).
  - Right: **Save to Entry (`✓`)** circular button.

---

### 2.6 Dream Journal Screen (`/dreams`) & Dream Editor (`/dreams/new`)
- **Aesthetic:** Deep twilight indigo & starlight gold tint (`#0F172A` with subtle crescent moon & star accents).
- **Top App Bar:** Serif title `Dream Journal`, Filter by Lucidity icon.
- **Dream Cards:** Crescent moon badge, Serif dream title, date, **Lucidity 1–5 star indicator**, **Dream Symbol Chips** (e.g. `Flying`, `Ocean`, `Mirror`), and excerpt.
- **Dream Editor Controls:** Title, Dream Story field, **Lucidity Slider (1–5)**, **Sleep Quality Chips** (`Restful`, `Vivid`, `Nightmare`, `Recurring`), **Symbol Tag Adder**, and `Save Dream` button.
- **FAB:** Round `+` / crescent moon FAB.

---

### 2.7 Media Libraries: Photos (`/photos`), Audio (`/audio`), Videos (`/videos`)
- **Top App Bar:** Serif title (`Photos` / `Audio` / `Videos`), total count subtitle (`48 memories`).
- **Photos Screen:** Clean 3-column masonry/square photo grid grouped by month; tapping opens full-screen viewer with `Open Diary Entry` button.
- **Audio Screen:** Vertical list of voice note cards with circular Play/Pause button, scrubber slider, duration, entry title, and `Open Entry` arrow.
- **Videos Screen:** 2-column rounded video thumbnail cards with centered translucent Play button, duration pill (`0:35`), and date.

---

### 2.8 Archival Timeline (`/search/timeline`) & Search Screen (`/search`)
- **Archival Timeline:** Vertical vintage timeline spine on the left with glowing circular node dots for each date/month, connected to elevated entry cards on the right with photo thumbnails and mood badges.
- **Search Screen:**
  - Top rounded **Search Bar** with back button, text field (`Search memories, moods, places...`), and Clear (`✕`) button.
  - Filter Chips: `All`, `Mood`, `Category`, `Date Range`, `Has Photos`, `Has Audio`.
  - Matching Entry Cards with highlighted search terms.

---

### 2.9 World Map & Footsteps Screen (`/footsteps`)
- **Top Overlay:** Floating rounded **Search Place Bar** (`Search places or memories...`) + back button.
- **Full-Screen Interactive Map:** Styled vintage/dark map tiles with glowing teardrop **Memory Pins** clustered by city/location.
- **Right Floating Controls:** `My Location (GPS)` circular button + `Filter by Year` button.
- **Bottom Memory Preview Card (appears when tapping a pin):** Rounded glass card showing place name, entry date, Serif entry title, 2-line snippet, and `Open Memory` button.

---

## 3. SAFINA AI COMPANION & INSIGHTS SCREENS

### 3.1 Safina AI Companion Chat Screen (`/ai`) — FLAGSHIP SCREEN
- **Top App Bar:**
  - Left: **History Drawer icon** (`history` clock icon) + Serif title `Safina` (or user's custom companion name).
  - Right: **Insights Shortcut icon** (sparkle/chart) + **New Chat icon** (chat bubble with `+`).
- **Mode Switcher Bar (directly below App Bar):**
  - Centered segmented pill toggle with 2 equal buttons:
    - Left segment: `[Chat Icon] Talk with Safina`
    - Right segment: `[Search Icon] Diary Search`
- **Chat Message Area:**
  - **Safina Bubbles (left-aligned):** Warm frosted card (`18px` radius) with subtle star/sparkle avatar, empathetic serif/sans-serif response, and optional **Diary Citation Chips** (tappable pills linking to referenced entries).
  - **User Bubbles (right-aligned):** Soft primary-accent tinted rounded bubbles (`18px` radius).
  - **Interactive Action Cards (when Safina proposes edits/actions):** Clean confirmation card with `Approve` (filled) and `Dismiss` (text) buttons.
- **Bottom Composer Bar (above Bottom Dock):**
  - Rounded text input pill (`Ask Safina anything...` or `Search your diary with AI...`) + circular primary **Send arrow button (`↑`)**.
- **Chat History Sidebar (slides from left):**
  - `New Conversation` filled button, list of past chats with **Star**, **Lock (private chat)**, **Rename**, and **Delete** icons.
- **Bottom:** Standard **Compact 3D Glassmorphic Bottom Dock** with `Safina` active.

---

### 3.2 Insights Hub (`/insights`), Statistics (`/statistics`) & AI Analysis (`/analysis`)
- **Top App Bar:** Serif title `Insights` / `Statistics`, Period selector chips (`7D`, `30D`, `Year`, `All`).
- **KPI Summary Grid (2×2 glass cards):**
  - `Total Entries`, `Words Written`, `Current Streak 🔥`, `Longest Streak 🏆`.
- **Charts & Cards:**
  - **Mood Distribution Card:** Donut chart + color-coded mood legend pills.
  - **Writing Activity Heatmap:** GitHub-style calendar grid shaded by daily word count.
  - **Quick Links Grid:** Cards leading to `Mood Intelligence`, `Emotion Arc`, `Life Correlator`, `Time Mirror`, `Diary Wrapped`, `Sunday Summary`.

---

### 3.3 Deep Analytics Screens
- **Mood Intelligence (`/analysis/mood-intelligence`):** Emotional balance score gauge, top uplifting triggers & drain triggers chips, AI narrative insight card.
- **Emotion Arc (`/analysis/emotion-arc`):** Full-width smooth gradient spline line chart tracing emotional valence over days/weeks with tappable data nodes.
- **Life Correlator (`/analysis/life-correlator`):** Correlation cards linking habits/categories/places to mood lift (e.g. `Morning Walk → +24% Peaceful`).
- **Time Mirror (`/analysis/time-mirror`):** Split "Then vs. Now" reflective comparison cards showing how themes and tone evolved over 6–12 months.
- **Diary Wrapped (`/wrapped`):** Vibrant story-style full-screen annual recap cards with progress bars at top, big serif stats (`142 Memories`, `Top Mood: Grateful`), and `Share Recap` button at bottom.
- **Sunday Summary (`/sunday-summary`):** Vintage broadsheet newspaper-styled weekly digest card with serif masthead `THE SUNDAY SUMMARY`, highlights of the week, quote of the week, and `Generate New Summary` button.

---

### 3.4 Daily Rituals (`/rituals`), Routine (`/routine`) & Reflection (`/reflection`)
- **Daily Rituals & Routine:**
  - Segmented toggle `Morning` | `Evening`.
  - Circular progress ring (`3 of 5 completed`).
  - Interactive checklist cards with custom icons, checkboxes, streak count, and `+ Add Ritual` FAB.
- **Reflection Screen:**
  - Calm centered **Prompt Card** with serif question (e.g., *"What small moment today made you pause?"*), `Shuffle Prompt` icon button, `Write Answer` filled button, and `History` icon in App Bar.

---

## 4. KEEPSAKES & RELATIONSHIPS SCREENS

### 4.1 Gratitude Jar Screen (`/gratitude`)
- **Top App Bar:** Serif title `Gratitude Jar`, total notes counter pill (`24 notes`).
- **Hero Centerpiece:** Illustrated translucent **vintage glass jar** glowing softly, filled with folded pastel parchment slips.
- **Action Buttons Row (below jar):**
  - Primary Filled Button: `+ Add Gratitude`
  - Outlined Button: `✨ Pick a Random Note`
- **Notes Feed Below:** Pastel/parchment note cards showing gratitude text and date.

---

### 4.2 Time Capsules (`/time-capsules`)
- **Top App Bar:** Serif title `Time Capsules`, Filter chips (`Sealed`, `Ready to Open`, `Opened`).
- **Capsule Cards:** Vintage sealed envelope/capsule card with **3D Wax Seal emblem**, Serif title, target unlock date (`Unlocks Jan 1, 2027`), and countdown badge (`31 days left`) or glowing `Open Capsule` button when unlocked.
- **Editor:** Title, letter body, **Unlock Date Picker**, Wax Seal selector, and `Seal Capsule` button.
- **Reveal Screen:** Dramatic celebratory unsealing card showing the broken wax seal, original writing date, and full letter.

---

### 4.3 Letter to God (`/letters`)
- **Top App Bar:** Serif title `Letter to God`, `+ Write Letter` FAB.
- **Body:** Serene parchment letter cards with subtle gold border, date, optional Wax Seal emblem, and privacy lock badge.
- **Editor:** Clean distraction-free parchment writing page with `Seal with Wax` and `Save` buttons.

---

### 4.4 Wax Seal Carver Workshop (`/workshop/wax-seal`)
- **Top App Bar:** `←` Back + Serif title `Wax Seal Carver`.
- **Top Live Preview Stage:** Large centered **3D embossed circular wax seal** (`140x140px`) with realistic molten rim shadows and metallic sheen.
- **Customization Controls Below:**
  - **Wax Color Swatches Row:** Circular color dots (Crimson `#991B1B`, Royal Gold `#D4AF37`, Forest `#166534`, Midnight `#1E3A8A`, Plum `#6B21A8`, Obsidian `#1C1917`).
  - **Rim Style Chips:** `Classic Molten`, `Scalloped`, `Vintage Ring`, `Double Crest`.
  - **Emblem / Monogram Picker Grid:** Botanical leaf, Crescent moon, Quill, Heart, Crown, Compass, Star, or custom initials input.
- **Bottom Action Button:** Full-width filled button `Save as Default Seal`.

---

### 4.5 Circle of Trust (`/relationships`) & Contacts (`/contacts`)
- **Top App Bar:** Serif title `Circle of Trust`, `+ Add Person` FAB.
- **Filter Chips:** `All`, `Inner Circle`, `Family`, `Friends`, `Mentors`.
- **Person Cards:** Circular avatar, bold name, relationship tier pill, entry mention count (`14 memories`), and tap to view all entries mentioning them.

---

## 5. SETTINGS, CUSTOMIZATIONS, BACKUP & SECURITY SCREENS

### 5.1 Settings Screen (`/settings`) — EXACT 5-SECTION ORDER
- **Top App Bar:** `←` Back + Serif title `Settings`.
- **Scrollable Body (`24px` padding), EXACTLY in this order top-to-bottom:**
  1. **Section 1 — `My journal` (TOP OF PAGE):**
     - Rounded Card containing: Circular **User Avatar** (`44px`), Bold name (`Awab Hammad`), muted subtitle `Stored on this device`, and right-aligned outlined pill button `[ID Badge Icon] Profile`.
  2. **Section 2 — `Appearance` (SECOND SECTION):**
     - Rounded Card containing:
       - **Vintage Journal Binding** horizontal/grid selector for the 5 collectible themes (`📜 Antique Leather`, `🌒 Midnight Noir`, `🌿 Botanical Herbarium`, `🏺 Royal Arabesque`, `🖋️ Minimalist Manuscript`).
       - Divider.
       - **Theme Mode** title + subtitle + 3-segment toggle button: `[Sun] Light` | `[Moon] Dark` | `[Auto] System`.
  3. **Section 3 — `General`:**
     - Grouped Card with 5 list tiles (each has a **30×30 circular white icon badge** on left + title + 1-line subtitle + right chevron `>`):
       1. `Customizations` — *Theme, color seed, app icon, fonts, day colors, shortcuts*
       2. `Data & Backup` — *Google Drive snapshots, media upload policy, export & vault*
       3. `Storage Management` — *Local media, cache & Google Drive quota*
       4. `Language` — *English (English)*
       5. `Reminders` — *Daily writing, On This Day & Gratitude Jar*
  4. **Section 4 — `Journal`:**
     - Grouped Card with circular white icon badges + chevrons:
       1. `Categories & Moods`
       2. `Security & App Lock`
       3. `Safina AI Settings`
       4. `Google Calendar`
       5. `Gmail Digest`
       6. `Recently Deleted`
       7. `Features Guide`
  5. **Section 5 — `About Developer & Support`:**
     - Card with developer info, app version badge, GitHub / Support / Privacy links.

---

### 5.2 Customizations Screen (`/settings/customizations`)
- **Top App Bar:** `←` Back + Serif title `Customizations` + `⋮` overflow menu (`Reset to Defaults`).
- **Section: `APPEARANCE`**
  - `Theme Mode` row with compact icon-only 3-segment toggle (`Sun` | `Moon` | `Auto`).
  - `Color Seed` row with colored circle swatch + `>`.
  - `App Icon` row with rounded-square icon preview + label (`Icon 1`–`Icon 15`) + `>`.
    - **App Icon Picker Bottom Sheet:** Title `Choose App Icon (15 styles)`, **4-column grid of ONLY the 15 custom illustrated icons** (floral, moon, jar, cherry blossom, writing girl, open book, hourglass, feather, glowing door, writing boy, etc. — NO old basic leather/leaf/star icons), selected icon has a glowing primary border.
  - `App Name` row with edit pencil icon.
- **Section: `TEXT & TYPOGRAPHY`**
  - `Font Size` (`Normal (100%)`), `Font Family` (`Serif / Georgia`), `Font Weight` (`Regular`).
- **Section: `ADVANCED`**
  - `Day Colors`, `List Style`, `Home Quick Shortcuts` (toggle chips for the left-side Home buttons).

---

### 5.3 Data & Backup Screen (`/settings/data-backup`)
- **Top App Bar:** `←` Back + Serif title `Data & Backup`.
- **Section: `CLOUD BACKUP (GOOGLE DRIVE)`**
  - `Find existing backups` (history icon, shown when signed out).
  - `Google Drive Backup` (Google Drive circular icon, last backup date subtitle, right-aligned filled tonal **`Backup`** button).
  - `Restore from Google Drive` (cloud download icon, subtitle `Sign in and restore your journal, moods, photos & profile`, right-aligned outlined **`Restore`** button — opens bottom sheet listing snapshots with `Restore` buttons).
  - `Media Upload Policy` (`Wi-Fi & Mobile Data` + `>`).
  - `Drive Snapshots (N)` expandable list (when signed in with snapshots, each row has `Restore` and trash icon).
- **Section: `LOCAL BACKUP & MIGRATION`**
  - `Export & Smart Import` (`Export JSON/PDF/TXT or import StoryPad/Dear Diary files` + `>`).
  - `Zero-Knowledge E2EE Vault` (`12-word recovery phrase AES-256-GCM backup & restore` + `>`).
- **Section: `STORAGE`**
  - `Storage Management` + `Media Compression Quality`.

---

### 5.4 Security, E2EE Vault & Utility Screens (Concise Button Specs)
- **Zero-Knowledge E2EE Vault (`/security/e2ee`):** 12-word numbered mnemonic seed grid (`3×4` chips), `Copy Phrase` button, `Create Encrypted Vault` filled button, `Restore from Vault File` outlined button.
- **Bank Vault (`/bank-vault`):** Biometric-locked screen listing encrypted private notes/credentials cards with masked dots, reveal eye icon, copy icon, and `+ Add Secret` FAB.
- **Profile Screen (`/profile`):** Large circular editable avatar (`96px`) with camera badge, Display Name field, Bio field, `Save Profile` filled button.
- **Reminders Screen (`/reminders`):** Toggle switches + time pickers for `Daily Writing Reminder`, `On This Day Memories`, and `Gratitude Jar Nudge`.
- **Storage Management (`/settings/storage`):** Visual horizontal segmented storage bar (Database, Photos, Audio, Videos, Cache), breakdown list, `Clear Cache` outlined button, Google Drive quota bar.
- **Export & Smart Import (`/export`):** Format selector cards (`JSON Backup`, `Printable PDF Book`, `Plain Text`), `Export Now` button, `Import StoryPad / Dear Diary JSON` button.
- **Categories & Moods (`/categories`):** Two tabs (`Categories` | `Moods`), editable list with emoji/color badges, `+ Add` FAB.
- **Security Settings (`/settings/security`):** Toggles for `App Lock (PIN)`, `Biometric Unlock`, `Auto-Lock Timer` selector, `Change PIN`.
- **Safina AI Settings (`/settings/ai`):** Companion Name field, Personality Tone chips (`Warm`, `Poetic`, `Analytical`, `Stoic`), AI Provider selector (`Gemini`, `OpenAI`, `Anthropic`, `Local`), API Key input field, `Test Connection` button.
- **Recently Deleted / Trash (`/trash`):** List of soft-deleted entries with `Restore` and `Delete Forever` icons, plus `Empty Trash` button in App Bar.
- **Features Guide (`/guide`):** Illustrated onboarding/feature cards explaining every capability of Dear Diary with `Try Now` buttons.

---

## 6. COPY-PASTE MASTER PROMPT TEMPLATE

Use this template whenever you want to generate a screen:

```text
[PASTE SECTION 0 "STRICT AI IMAGE GENERATION INSTRUCTIONS" HERE]

MODE: Dark Mode (Midnight Noir #0B0F17 background, #131B29 cards, #E8A0BF / #D97706 accent, #F8FAFC text)
[OR: Light Mode (Antique Leather Parchment #FDFBF7 background, #F7F3E9 cards, #8B4513 accent, #2D241E text)]

SCREEN TO GENERATE:
[PASTE THE EXACT SCREEN SECTION FROM ABOVE, e.g. Section 1.3 Home / Today Timeline Screen]

EXTRA REALISM DETAILS:
- Crisp anti-aliased UI rendering, pixel-aligned icons, realistic spacing and padding.
- Every single button, icon, badge, and label must appear in the exact position described above.
- Do not add any extra buttons, floating watermarks, or placeholder lorem ipsum text.
```
