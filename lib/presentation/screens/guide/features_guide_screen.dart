import 'package:flutter/material.dart';
import '../../../core/routing/navigation_extensions.dart';

class FeaturesGuideScreen extends StatefulWidget {
  const FeaturesGuideScreen({super.key});

  @override
  State<FeaturesGuideScreen> createState() => _FeaturesGuideScreenState();
}

class _GuideItem {
  const _GuideItem({
    required this.title,
    required this.icon,
    required this.category,
    required this.summary,
    required this.steps,
    this.badgeColor,
  });

  final String title;
  final IconData icon;
  final String category;
  final String summary;
  final List<String> steps;
  final Color? badgeColor;
}

class _FeaturesGuideScreenState extends State<FeaturesGuideScreen> {
  String _selectedCategory = 'All';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  static const List<String> _categories = [
    'All',
    'Editor & Writing',
    'Security & Locks',
    'Safina AI',
    'Contacts & Sharing',
    'Bank Vault',
    'Letters to God',
    'Reminders & Cloud',
  ];

  static const List<_GuideItem> _guideItems = [
    _GuideItem(
      title: 'Inline Lock (Confidential Secret)',
      icon: Icons.lock_outline,
      category: 'Security & Locks',
      badgeColor: Colors.amber,
      summary:
          'Protects secret paragraphs, sensitive thoughts, or private links inside your diary entry behind encryption.',
      steps: [
        '1. Highlight any text inside your diary editor or tap the Lock icon on the toolbar.',
        '2. Choose to lock it with your App PIN, custom Inline Password, or Fingerprint.',
        '3. The text transforms into a solid confidential card with a lock badge.',
        '4. Tap "Unlock" to reveal the content during your active reading session.',
        '5. Exiting the entry or backgrounding the app automatically re-locks it.',
      ],
    ),
    _GuideItem(
      title: 'Attach Photo & Album View',
      icon: Icons.add_photo_alternate_outlined,
      category: 'Editor & Writing',
      badgeColor: Colors.blue,
      summary:
          'Embeds photos directly into your notebook page with automatic thumbnail compression.',
      steps: [
        '1. In the editor toolbar, tap the Photo icon (📷).',
        '2. Select "Choose from Gallery" or "Take Photo" with your camera.',
        '3. An inline [📷 PHOTO] chip appears seamlessly on your notebook ruling lines.',
        '4. Tap the chip to view full-screen with pinch-to-zoom and caption options.',
        '5. All photos are automatically organized in the "Photos" album screen.',
      ],
    ),
    _GuideItem(
      title: 'Voice Notes & Audio Upload',
      icon: Icons.mic_none_outlined,
      category: 'Editor & Writing',
      badgeColor: Colors.purple,
      summary:
          'Record crystal-clear voice memos or upload existing audio files (.mp3, .wav, .m4a) from your device.',
      steps: [
        '1. Tap the Microphone icon on the toolbar to open the voice recorder.',
        '2. Tap "Record" to speak your mind, pause if needed, and tap "Done".',
        '3. Or choose "Upload Audio" to import pre-existing music or voice files.',
        '4. A playable inline audio waveform card is placed directly at your cursor.',
        '5. Listen with full play, pause, seek, and background playback support.',
      ],
    ),
    _GuideItem(
      title: 'Attach & Play Inline Video',
      icon: Icons.videocam_outlined,
      category: 'Editor & Writing',
      badgeColor: Colors.deepOrange,
      summary:
          'Embed high-definition videos into your diary entries with built-in privacy locks.',
      steps: [
        '1. In the toolbar, tap the Video icon (🎥).',
        '2. Pick any video (.mp4, .mov, .mkv, .webm) up to 250 MB.',
        '3. An inline video chip with duration badge is inserted into the entry.',
        '4. Protect your video with password or fingerprint if desired.',
        '5. Tap to open the video dialog with full playback controls.',
      ],
    ),
    _GuideItem(
      title: 'Multi-Method App Lock & Biometrics',
      icon: Icons.fingerprint,
      category: 'Security & Locks',
      badgeColor: Colors.teal,
      summary:
          'Secure your entire journal with PIN, Alphanumeric Word Lock, Pattern Grid, or Fingerprint.',
      steps: [
        '1. Open "Settings" → "Security & App Lock".',
        '2. Toggle App Lock on and select your preferred lock type.',
        '3. Enable "Biometric Unlock" to use your device fingerprint or face.',
        '4. Whenever you open Dear Diary, you are prompted to verify your identity.',
        '5. 5 failed attempts trigger exponential lockout protection for security.',
      ],
    ),
    _GuideItem(
      title: 'How to Get Free AI API Keys & Connect Models',
      icon: Icons.vpn_key_outlined,
      category: 'Safina AI',
      badgeColor: Colors.teal,
      summary:
          'Step-by-step instructions on getting free/paid API keys from Groq, OpenRouter, NVIDIA, or Gemini, and integrating them into Dear Diary.',
      steps: [
        '1. GROQ (Recommended - 100% Free & Lightning Fast):',
        '   • Visit https://console.groq.com/keys and sign up with Google or GitHub.',
        '   • Click "Create API Key", give it a name, and copy the secret key.',
        '   • In Dear Diary, open Settings -> AI Assistant -> Choose "Groq" -> Paste key.',
        '   • Select your favorite model (e.g. Llama 3.3 70B, Qwen 32B, or GPT-OSS).',
        '2. OPENROUTER (Free & Paid - 200+ Top Models):',
        '   • Visit https://openrouter.ai/keys and sign in.',
        '   • Create a free API key and copy it.',
        '   • In Dear Diary AI Settings, select "OpenRouter" and paste your key.',
        '   • Select any model: DeepSeek-R1 (Free), Qwen-30B (Free), or GPT/Claude.',
        '3. NVIDIA NIM (Free 1,000 Credits):',
        '   • Visit https://build.nvidia.com and register.',
        '   • Generate an API key under your profile and copy it.',
        '   • In Dear Diary AI Settings, select "NVIDIA NIM" and paste the key.',
        '4. GOOGLE GEMINI (Free Tier Available):',
        '   • Visit https://aistudio.google.com -> "Get API Key" -> Copy -> Paste in Dear Diary.',
        '5. TEST YOUR CONNECTION:',
        '   • Tap "Test Connection" in AI Settings to verify with 1-tap before chatting.',
      ],
    ),
    _GuideItem(
      title: 'Safina AI: Talk & Diary Search Modes',
      icon: Icons.auto_awesome_outlined,
      category: 'Safina AI',
      badgeColor: Colors.indigo,
      summary:
          'Your warm, empathetic AI companion (سفینہ) with dual operational modes.',
      steps: [
        '1. Open the "Safina" tab from the bottom bar or navigation sidebar.',
        '2. Use the toggle at the top to choose your mode:',
        '   • "Talk Mode": Heart-to-heart conversational companion for emotional support and reflection.',
        '   • "Diary Search Mode": Precise retrieval over your past entries with exact date citations.',
        '3. Customize your AI provider (Groq, OpenRouter, Gemini, NVIDIA, Claude) in Settings.',
      ],
    ),
    _GuideItem(
      title: 'Private Contacts with ATM Cards',
      icon: Icons.contact_phone_outlined,
      category: 'Contacts & Sharing',
      badgeColor: Colors.cyan,
      summary:
          'Private address book presented in stylish ATM/Bank Card designs with instant WhatsApp and Phone actions.',
      steps: [
        '1. Open "Contacts" from the navigation menu.',
        '2. Tap "Add Contact" to save a person\'s name, phone, WhatsApp, email, or photo.',
        '3. Choose a luxury gradient color for their card.',
        '4. Tap the phone number on their card to instantly Call or launch a WhatsApp chat.',
        '5. Tap "Share" on the card to export contact details via system share sheet.',
      ],
    ),
    _GuideItem(
      title: 'Bank & Financial Vault',
      icon: Icons.account_balance_outlined,
      category: 'Bank Vault',
      badgeColor: Colors.green,
      summary:
          'Ultra-secure, biometric-protected vault for credit cards, bank accounts, and sensitive credentials.',
      steps: [
        '1. Tap "Bank Vault" in the navigation menu.',
        '2. Verify your Fingerprint or PIN to gain entry (locked by default).',
        '3. Add Debit/Credit cards with bank name, card number, expiry, and CVV.',
        '4. Numbers are securely masked (•••• 1234) with tap-to-reveal eye icon.',
        '5. Copy credentials with 1-tap clipboard auto-clear notice.',
      ],
    ),
    _GuideItem(
      title: 'Letters to God (Zero-Knowledge)',
      icon: Icons.mark_email_unread_outlined,
      category: 'Letters to God',
      badgeColor: Colors.amber,
      summary:
          'Sacred, private space for personal prayers, confessions, hopes, and reflections.',
      steps: [
        '1. Open "Letter to God" and tap "Write a Letter".',
        '2. Choose from 15 bilingual categories (Dua, Hope, Forgiveness, Gratitude, etc.).',
        '3. Letters are kept strictly isolated from normal diary entries and AI search.',
        '4. Encrypted with zero-knowledge keys on your device.',
        '5. Review your spiritual journey anytime in your sacred private letter archive.',
      ],
    ),
    _GuideItem(
      title: 'Offline Calendar & Reminders',
      icon: Icons.alarm_outlined,
      category: 'Reminders & Cloud',
      badgeColor: Colors.redAccent,
      summary:
          'Create reminders and birthday alerts that ring even when your device is completely offline.',
      steps: [
        '1. Open "Reminders" from the navigation menu.',
        '2. Tap "Add Reminder" and enter title, date, time, and custom note.',
        '3. The reminder notification rings at the exact scheduled time with sound.',
        '4. Action options: tap "Done" to mark complete or "Remind Me in 10 Min" to snooze.',
        '5. 100% offline-first: works without any internet or cloud connection.',
      ],
    ),
    _GuideItem(
      title: 'Back up your journal',
      icon: Icons.cloud_done_outlined,
      category: 'Reminders & Cloud',
      badgeColor: Colors.blueGrey,
      summary: 'Journal entries save on this device. Open Data & Backup for a portable copy.',
      steps: [
        '1. Choose Data & Backup in Settings.',
        '2. Choose Backup to connect your Google Drive, or export a local recovery vault.',
        '3. On the new device, find your Drive snapshot or import the vault with its recovery phrase.',
      ],
    ),
    _GuideItem(
      title: 'Customizations & Live Launcher Icon (v5.0)',
      icon: Icons.palette_outlined,
      category: 'Editor & Writing',
      badgeColor: Colors.teal,
      summary:
          'Customize Theme Mode, Color Seed, live Android Launcher Icon, App Name, Font Size/Family/Weight, Day Colors, Entry List Style, and Home Shortcuts.',
      steps: [
        '1. Open Settings → General → Customizations.',
        '2. Pick your Color Seed or switch Theme Mode (Light / Dark / System).',
        '3. Tap App Icon to switch your Android home-screen icon live.',
        '4. Customize Font Size, Family, Weight, Weekday Day Colors, and floating Home Shortcuts.',
      ],
    ),
    _GuideItem(
      title: 'WhatsApp-Style Google Drive Backup & Storage Manager',
      icon: Icons.cloud_done_outlined,
      category: 'Reminders & Cloud',
      badgeColor: Colors.green,
      summary:
          'Complete snapshot backup & restore of entries, dates, moods, photos, audio, Gratitude Jar, Time Capsules, Letters, and Customizations.',
      steps: [
        '1. Open Settings → General → Data & Backup.',
        '2. Choose your Media Upload Policy (Wi-Fi Only, Wi-Fi & Mobile Data, or Text-Only) and Compression Quality.',
        '3. Tap "Back Up Now" to save a full GZip snapshot + media to your hidden Google Drive AppData folder.',
        '4. Visit Storage Management to inspect local media/cache usage and your Google Drive cloud quota.',
      ],
    ),
    _GuideItem(
      title: '20+ Languages, RTL & Smart Rituals',
      icon: Icons.translate_rounded,
      category: 'Reminders & Cloud',
      badgeColor: Colors.deepPurple,
      summary:
          'Full Right-to-Left (RTL) layout for Urdu & Arabic, 20 languages, and recurring Smart Rituals reminders.',
      steps: [
        '1. Open Settings → General → Language to switch among 20 languages (including Urdu & Arabic RTL).',
        '2. Open Settings → General → Reminders → Smart Rituals to schedule Daily Writing, On This Day, and Gratitude Jar reminders.',
      ],
    ),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = _guideItems.where((item) {
      final matchesCat =
          _selectedCategory == 'All' || item.category == _selectedCategory;
      final q = _searchQuery.toLowerCase().trim();
      final matchesQuery = q.isEmpty ||
          item.title.toLowerCase().contains(q) ||
          item.summary.toLowerCase().contains(q) ||
          item.steps.any((s) => s.toLowerCase().contains(q));
      return matchesCat && matchesQuery;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Features & Icons Guide'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(104),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val),
                  decoration: InputDecoration(
                    hintText: 'Search icons & features...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: _categories.map((cat) {
                    final isSel = _selectedCategory == cat;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FilterChip(
                        selected: isSel,
                        label: Text(cat),
                        onSelected: (_) => setState(() => _selectedCategory = cat),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
      body: filtered.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.search_off, size: 64, color: theme.dividerColor),
                  const SizedBox(height: 12),
                  Text('No features found for "$_searchQuery"',
                      style: TextStyle(color: theme.textTheme.bodySmall?.color)),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: filtered.length,
              itemBuilder: (ctx, idx) {
                final item = filtered[idx];
                final color = item.badgeColor ?? theme.colorScheme.primary;

                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: theme.dividerColor.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header: Icon + Title + Category Chip
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(item.icon, color: color, size: 24),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    item.category,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: color,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          item.summary,
                          style: TextStyle(
                            fontSize: 13,
                            color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.85),
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Divider(height: 1),
                        const SizedBox(height: 12),
                        const Text(
                          'HOW TO USE:',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...item.steps.map(
                          (step) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.arrow_right_rounded, size: 20),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    step,
                                    style: const TextStyle(fontSize: 12.5, height: 1.35),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
