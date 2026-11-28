import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/ai/core/ai_config.dart';
import '../../../services/ai/core/ai_preset_models.dart';
import '../../../services/ai/core/ai_settings_store.dart';
import '../../../services/ai/core/ai_types.dart';
import '../../providers/ai_providers.dart';
import '../../widgets/companion_persona_card.dart';

/// Settings screen for AI provider selection and API key configuration (Task 32).
class AISettingsScreen extends ConsumerStatefulWidget {
  const AISettingsScreen({super.key});

  @override
  ConsumerState<AISettingsScreen> createState() => _AISettingsScreenState();
}

class _AISettingsScreenState extends ConsumerState<AISettingsScreen> {
  final TextEditingController _apiKeyController = TextEditingController();
  final TextEditingController _baseUrlController = TextEditingController();
  final TextEditingController _modelController = TextEditingController();

  String _selectedProvider = 'none';
  bool _obscureKey = true;
  bool _testing = false;
  String? _testMessage;
  bool? _testSuccess;

  static const List<Map<String, String>> _availableProviders = [
    {'id': 'none', 'label': 'None'},
    {'id': 'openai', 'label': 'OpenAI'},
    {'id': 'gemini', 'label': 'Google Gemini'},
    {'id': 'openrouter', 'label': 'OpenRouter'},
    {'id': 'nvidia', 'label': 'NVIDIA NIM'},
    {'id': 'groq', 'label': 'Groq'},
    {'id': 'claude', 'label': 'Anthropic Claude'},
    {'id': 'grok', 'label': 'xAI Grok'},
    {'id': 'zai', 'label': 'Z.ai'},
    {'id': 'custom', 'label': 'Custom (OpenAI-compatible)'},
    {'id': 'mock', 'label': 'Mock (Offline / Test)'},
  ];

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    _baseUrlController.dispose();
    _modelController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final store = ref.read(aiSettingsStoreProvider);
    final provider = await store.getActiveProvider();
    final key = await store.getApiKey(provider);
    final baseUrl = await store.getBaseUrl(provider);
    final model = await store.getModel(provider);

    if (mounted) {
      setState(() {
        _selectedProvider = provider;
        _apiKeyController.text = key ?? '';
        _baseUrlController.text = baseUrl ?? '';
        _modelController.text = model ?? '';
      });
    }
  }

  Future<void> _selectProvider(String provider) async {
    final store = ref.read(aiSettingsStoreProvider);
    await store.setActiveProvider(provider);
    final key = await store.getApiKey(provider);
    final baseUrl = await store.getBaseUrl(provider);
    final model = await store.getModel(provider);

    if (mounted) {
      setState(() {
        _selectedProvider = provider;
        _apiKeyController.text = key ?? '';
        _baseUrlController.text = baseUrl ?? '';
        _modelController.text = model ?? '';
        _testMessage = null;
        _testSuccess = null;
      });
    }

    ref.invalidate(activeAIProviderNameProvider);
    ref.invalidate(primaryAIProviderProvider);
  }

  Future<void> _saveKey(String value) async {
    final store = ref.read(aiSettingsStoreProvider);
    await store.setApiKey(_selectedProvider, value);
    ref.invalidate(primaryAIProviderProvider);
  }

  Future<void> _saveBaseUrl(String value) async {
    final store = ref.read(aiSettingsStoreProvider);
    await store.setBaseUrl(_selectedProvider, value);
    ref.invalidate(primaryAIProviderProvider);
  }

  Future<void> _saveModel(String value) async {
    final store = ref.read(aiSettingsStoreProvider);
    await store.setModel(_selectedProvider, value);
    ref.invalidate(primaryAIProviderProvider);
  }

  Future<void> _deleteKey() async {
    final store = ref.read(aiSettingsStoreProvider);
    await store.setApiKey(_selectedProvider, null);
    setState(() {
      _apiKeyController.clear();
      _testMessage = null;
      _testSuccess = null;
    });
    ref.invalidate(primaryAIProviderProvider);
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _testMessage = null;
      _testSuccess = null;
    });

    try {
      final aiProvider = await ref.read(primaryAIProviderProvider.future);
      final error = await aiProvider.testConnection();

      if (mounted) {
        setState(() {
          _testing = false;
          if (error == null) {
            _testSuccess = true;
            _testMessage = 'Connected: AI provider is ready.';
          } else {
            _testSuccess = false;
            _testMessage = error.message;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _testing = false;
          _testSuccess = false;
          _testMessage = 'Connection test failed: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('AI Assistant'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Provider', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              'Select an AI provider. API keys are encrypted in secure storage and never exposed.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _availableProviders.map((item) {
                final isSelected = _selectedProvider == item['id'];
                return ChoiceChip(
                  label: Text(item['label']!),
                  selected: isSelected,
                  onSelected: (_) => _selectProvider(item['id']!),
                );
              }).toList(),
            ),
            if (_selectedProvider != 'none' && _selectedProvider != 'mock') ...[
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('API Key', style: theme.textTheme.titleMedium),
                  if (_apiKeyController.text.isNotEmpty)
                    TextButton.icon(
                      onPressed: _deleteKey,
                      icon: const Icon(Icons.delete_outline, size: 16),
                      label: const Text('Remove Key'),
                      style: TextButton.styleFrom(
                        foregroundColor: theme.colorScheme.error,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              if (_apiKeyController.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Stored key: ${AISettingsStore.maskKey(_apiKeyController.text)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              TextField(
                controller: _apiKeyController,
                obscureText: _obscureKey,
                onChanged: _saveKey,
                decoration: InputDecoration(
                  hintText: _getApiKeyHint(_selectedProvider),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(_obscureKey
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                    onPressed: () =>
                        setState(() => _obscureKey = !_obscureKey),
                  ),
                ),
              ),
              if (_selectedProvider == 'custom') ...[
                const SizedBox(height: 16),
                Text('Base URL', style: theme.textTheme.titleSmall),
                const SizedBox(height: 6),
                TextField(
                  controller: _baseUrlController,
                  onChanged: _saveBaseUrl,
                  decoration: InputDecoration(
                    hintText: 'http://localhost:11434/v1',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
              if (_selectedProvider == 'custom' ||
                  _selectedProvider == 'openrouter' ||
                  _selectedProvider == 'groq' ||
                  _selectedProvider == 'claude' ||
                  _selectedProvider == 'nvidia' ||
                  _selectedProvider == 'grok' ||
                  _selectedProvider == 'zai') ...[
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Model Override (Optional)',
                        style: theme.textTheme.titleSmall),
                    if (AIPresetModels.forProvider(_selectedProvider).isNotEmpty)
                      TextButton.icon(
                        onPressed: () => _openModelSearchModal(
                          AIPresetModels.forProvider(_selectedProvider),
                        ),
                        icon: const Icon(Icons.search, size: 16),
                        label: const Text('Search Models'),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (AIPresetModels.forProvider(_selectedProvider).isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    key: ValueKey('model-dropdown-$_selectedProvider-${_modelController.text}'),
                    initialValue: AIPresetModels.forProvider(_selectedProvider)
                            .contains(_modelController.text)
                        ? _modelController.text
                        : null,
                    isExpanded: true,
                    menuMaxHeight: 400,
                    decoration: InputDecoration(
                      labelText: 'Select from preset models',
                      prefixIcon: const Icon(Icons.psychology_outlined, size: 20),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    hint: Text(
                      'Choose a model (${AIPresetModels.forProvider(_selectedProvider).length} available)…',
                      overflow: TextOverflow.ellipsis,
                    ),
                    items: [
                      for (final m in AIPresetModels.forProvider(_selectedProvider))
                        DropdownMenuItem<String>(
                          value: m,
                          child: Text(
                            m,
                            style: const TextStyle(fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (selected) {
                      if (selected != null) {
                        setState(() {
                          _modelController.text = selected;
                        });
                        _saveModel(selected);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: _modelController,
                  onChanged: (val) {
                    _saveModel(val);
                    setState(() {});
                  },
                  decoration: InputDecoration(
                    labelText: AIPresetModels.forProvider(_selectedProvider).isNotEmpty
                        ? 'Selected / Custom Model Name'
                        : null,
                    hintText: _getModelHint(_selectedProvider),
                    prefixIcon: const Icon(Icons.tune_outlined, size: 20),
                    suffixIcon: _modelController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              setState(() => _modelController.clear());
                              _saveModel('');
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  onPressed: _testing ? null : _testConnection,
                  icon: _testing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cable, size: 16),
                  label: Text(_testing ? 'Testing…' : 'Test Connection'),
                ),
              ),
              if (_testMessage != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      _testSuccess == true
                          ? Icons.check_circle_outline
                          : Icons.error_outline,
                      size: 18,
                      color: _testSuccess == true
                          ? Colors.green
                          : theme.colorScheme.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _testMessage!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: _testSuccess == true
                          ? Colors.green
                          : theme.colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 16),
              Text('Model Routing Defaults',
                  style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              ..._buildModelInfo(theme),
            ],
            const SizedBox(height: 24),
            const CompanionPersonaCard(),
            const SizedBox(height: 16),
            Card(
              elevation: 0,
              color: theme.colorScheme.surfaceContainerHighest,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.shield_outlined,
                        size: 20, color: theme.colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Privacy & Prompt Isolation Guarantee',
                            style: theme.textTheme.labelLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Private letters and locked journal blocks are NEVER passed to any AI model. '
                            'Diary content is strictly isolated within sandboxed boundaries.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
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
  }

  String _getApiKeyHint(String provider) => switch (provider) {
        'openai' => 'sk-proj-...',
        'gemini' => 'AIzaSy...',
        'openrouter' => 'sk-or-v1-...',
        'nvidia' => 'nvapi-...',
        'groq' => 'gsk_...',
        'claude' => 'sk-ant-api03-...',
        'grok' => 'xai-...',
        'zai' => 'zai-...',
        _ => 'Enter provider API key',
      };

  String _getModelHint(String provider) => switch (provider) {
        'openrouter' => 'e.g. anthropic/claude-3.5-sonnet',
        'nvidia' => 'e.g. meta/llama-3.1-70b-instruct',
        'groq' => 'e.g. llama-3.3-70b-versatile',
        'claude' => 'e.g. claude-3-5-sonnet-20241022',
        'grok' => 'e.g. grok-beta',
        'zai' => 'e.g. glm-4-flash',
        _ => 'e.g. llama3',
      };

  List<Widget> _buildModelInfo(ThemeData theme) {
    final providerName = _selectedProvider;
    if (providerName == 'none' || providerName == 'mock') return [];

    return [
      for (final task in AITask.values)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              SizedBox(
                width: 130,
                child: Text(
                  switch (task) {
                    AITask.classification => 'Quick tasks',
                    AITask.summarization => 'Summaries',
                    AITask.reasoning => 'Reasoning',
                    AITask.longContext => 'Long analysis',
                    AITask.embedding => 'Embeddings',
                  },
                  style: theme.textTheme.labelSmall,
                ),
              ),
              Expanded(
                child: Text(
                  AIConfig.defaultModelFor(providerName, task),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  void _openModelSearchModal(List<String> models) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetCtx) {
        String filter = '';
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final filtered = filter.trim().isEmpty
                ? models
                : models
                    .where((m) => m.toLowerCase().contains(filter.toLowerCase()))
                    .toList();

            return DraggableScrollableSheet(
              initialChildSize: 0.85,
              minChildSize: 0.5,
              maxChildSize: 0.95,
              expand: false,
              builder: (context, scrollController) {
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: TextField(
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: 'Search ${models.length} models…',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: filter.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () => setModalState(() => filter = ''),
                                )
                              : null,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onChanged: (val) => setModalState(() => filter = val),
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: ListView.separated(
                        controller: scrollController,
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final model = filtered[index];
                          final isSelected = _modelController.text == model;
                          return ListTile(
                            dense: true,
                            title: Text(
                              model,
                              style: TextStyle(
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                color: isSelected ? Theme.of(context).colorScheme.primary : null,
                              ),
                            ),
                            trailing: isSelected
                                ? const Icon(Icons.check, size: 18, color: Colors.green)
                                : null,
                            onTap: () {
                              setState(() {
                                _modelController.text = model;
                              });
                              _saveModel(model);
                              Navigator.of(sheetCtx).pop();
                            },
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}
