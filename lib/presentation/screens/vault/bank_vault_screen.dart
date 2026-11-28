import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/entities/financial_record.dart';
import '../../../services/security/app_lock_service.dart';
import '../../../services/vault/vault_service.dart';

class BankVaultScreen extends StatefulWidget {
  const BankVaultScreen({super.key});

  @override
  State<BankVaultScreen> createState() => _BankVaultScreenState();
}

class _BankVaultScreenState extends State<BankVaultScreen> {
  bool _isVaultUnlocked = false;
  bool _isLoading = true;
  List<FinancialRecord> _records = [];
  final Set<String> _revealedRecords = <String>{};

  static const List<List<Color>> _cardGradients = [
    [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)], // Deep Ocean
    [Color(0xFF141E30), Color(0xFF243B55)], // Royal Navy
    [Color(0xFF3E2723), Color(0xFF1B0000)], // Rich Espresso
    [Color(0xFF1A1A1A), Color(0xFF000000)], // Black Onyx
    [Color(0xFF870000), Color(0xFF190A05)], // Crimson Velvet
    [Color(0xFF134E5E), Color(0xFF71B280)], // Emerald Metallic
  ];

  @override
  void initState() {
    super.initState();
    _promptUnlock();
  }

  Future<void> _promptUnlock() async {
    setState(() => _isLoading = true);
    final canBio = await AppLockService.canCheckBiometrics();
    bool unlocked = false;

    if (canBio) {
      unlocked = await AppLockService.authenticateBiometric(
        localizedReason: 'Authenticate with fingerprint to access Bank Vault',
      );
    }

    if (!unlocked && mounted) {
      final passController = TextEditingController();
      unlocked = await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.shield_outlined, color: Colors.amber),
                  SizedBox(width: 8),
                  Text('Bank Vault Security'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (canBio) ...[
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                      ),
                      onPressed: () async {
                        final bioSuccess = await AppLockService.authenticateBiometric(
                          localizedReason: 'Authenticate with fingerprint to access Bank Vault',
                        );
                        if (bioSuccess && ctx.mounted) {
                          Navigator.of(ctx).pop(true);
                        }
                      },
                      icon: const Icon(Icons.fingerprint, color: Colors.teal, size: 24),
                      label: const Text('Unlock with Fingerprint'),
                    ),
                    const SizedBox(height: 14),
                    const Row(
                      children: [
                        Expanded(child: Divider()),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Text('OR ENTER PIN', style: TextStyle(fontSize: 11, color: Colors.grey)),
                        ),
                        Expanded(child: Divider()),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],
                  const Text(
                    'Your financial data is encrypted. Enter your App Lock PIN or Password to unlock:',
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passController,
                    obscureText: true,
                    autofocus: !canBio,
                    decoration: const InputDecoration(
                      hintText: 'PIN or Password',
                      prefixIcon: Icon(Icons.key),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    final valid = await AppLockService.verifySecret(passController.text.trim());
                    if (ctx.mounted) Navigator.of(ctx).pop(valid);
                  },
                  child: const Text('Unlock'),
                ),
              ],
            ),
          ) ??
          false;
    }

    if (mounted) {
      setState(() {
        _isVaultUnlocked = unlocked;
        _isLoading = false;
      });
      if (unlocked) {
        _loadRecords();
      }
    }
  }

  Future<void> _loadRecords() async {
    final records = await VaultService.instance.loadRecords();
    if (mounted) {
      setState(() => _records = records);
    }
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copied to clipboard. (Clear clipboard after use for security)'),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  static const List<String> _worldBanks = [
    'JPMorgan Chase',
    'Bank of America',
    'Wells Fargo',
    'Citibank',
    'Goldman Sachs',
    'Morgan Stanley',
    'HSBC',
    'Barclays',
    'Lloyds Bank',
    'Standard Chartered',
    'NatWest Bank',
    'BNP Paribas',
    'Credit Agricole',
    'Societe Generale',
    'Deutsche Bank',
    'UBS',
    'Banco Santander',
    'BBVA',
    'ING Bank',
    'Intesa Sanpaolo',
    'ICBC (Industrial and Commercial Bank of China)',
    'China Construction Bank',
    'Agricultural Bank of China',
    'Bank of China',
    'Mitsubishi UFJ Financial Group (MUFG)',
    'Sumitomo Mitsui Banking Corporation (SMBC)',
    'Mizuho Bank',
    'DBS Bank',
    'OCBC Bank',
    'UOB (United Overseas Bank)',
    'Emirates NBD',
    'First Abu Dhabi Bank (FAB)',
    'Dubai Islamic Bank',
    'Qatar National Bank (QNB)',
    'Al Rajhi Bank',
    'Saudi National Bank (SNB)',
    'State Bank of India (SBI)',
    'HDFC Bank',
    'ICICI Bank',
    'Axis Bank',
    'Punjab National Bank',
    'Meezan Bank',
    'Habib Bank Limited (HBL)',
    'United Bank Limited (UBL)',
    'MCB Bank',
    'Allied Bank Limited (ABL)',
    'Bank Alfalah',
    'Askari Bank',
    'Faysal Bank',
    'National Bank of Pakistan (NBP)',
    'Bank of Montreal (BMO)',
    'Royal Bank of Canada (RBC)',
    'TD Bank (Toronto-Dominion)',
    'Scotiabank',
    'Commonwealth Bank of Australia',
    'Westpac',
    'ANZ Bank',
    'National Australia Bank (NAB)',
    'Itaú Unibanco',
    'Banco do Brasil',
    'Standard Bank',
  ];

  static const List<String> _cardTypes = [
    'Debit',
    'Credit',
    'PayPak Debit',
    'PayPak',
    'Prepaid',
    'Virtual',
    'ATM Card',
  ];

  static const List<String> _cardBrands = [
    'PayPak',
    'Visa',
    'Mastercard',
    'American Express',
    'Discover',
    'JCB',
    'UnionPay',
    'RuPay',
    'Diners Club',
    'Maestro',
  ];

  static String _detectCardBrand(String number) {
    final clean = number.replaceAll(RegExp(r'\s+'), '');
    if (RegExp(r'^(9870|5889|5054|6049)').hasMatch(clean)) return 'PayPak';
    if (clean.startsWith('4')) return 'Visa';
    if (RegExp(r'^(5[1-5]|2[2-7])').hasMatch(clean)) return 'Mastercard';
    if (RegExp(r'^3[47]').hasMatch(clean)) return 'American Express';
    if (RegExp(r'^(6011|65|64[4-9])').hasMatch(clean)) return 'Discover';
    if (RegExp(r'^(352[89]|35[3-8][0-9])').hasMatch(clean)) return 'JCB';
    if (clean.startsWith('62')) return 'UnionPay';
    if (RegExp(r'^(508|60|6521|6522)').hasMatch(clean)) return 'RuPay';
    if (RegExp(r'^3(0[0-5]|[68])').hasMatch(clean)) return 'Diners Club';
    return 'Visa';
  }

  void _showAddRecordDialog() {
    final titleController = TextEditingController(text: 'Debit Card');
    final bankController = TextEditingController();
    final accountController = TextEditingController();
    final holderController = TextEditingController();
    final cardNumController = TextEditingController();
    final expiryController = TextEditingController();
    final cvvController = TextEditingController();
    final userController = TextEditingController();
    final passController = TextEditingController();
    final amountController = TextEditingController();
    final notesController = TextEditingController();
    var colorIdx = 0;
    var selectedCardType = 'Debit';
    var selectedCardBrand = 'Visa';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            top: 20,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'New Bank / Financial Card',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Autocomplete<String>(
                  initialValue: TextEditingValue(text: bankController.text),
                  optionsBuilder: (textEditingValue) {
                    if (textEditingValue.text.isEmpty) {
                      return _worldBanks.take(15);
                    }
                    return _worldBanks.where((bank) =>
                        bank.toLowerCase().contains(textEditingValue.text.toLowerCase()));
                  },
                  onSelected: (selection) {
                    bankController.text = selection;
                  },
                  fieldViewBuilder: (context, fieldTextEditingController, fieldFocusNode, onFieldSubmitted) {
                    fieldTextEditingController.addListener(() {
                      bankController.text = fieldTextEditingController.text;
                    });
                    return TextField(
                      controller: fieldTextEditingController,
                      focusNode: fieldFocusNode,
                      decoration: const InputDecoration(
                        labelText: 'Bank Name * (Search world bank or type custom)',
                        prefixIcon: Icon(Icons.account_balance),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedCardType,
                        decoration: const InputDecoration(
                          labelText: 'Card Type *',
                          prefixIcon: Icon(Icons.category_outlined),
                        ),
                        items: _cardTypes
                            .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setSheetState(() => selectedCardType = val);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedCardBrand,
                        decoration: const InputDecoration(
                          labelText: 'Card Network *',
                          prefixIcon: Icon(Icons.payment),
                        ),
                        items: _cardBrands
                            .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setSheetState(() => selectedCardBrand = val);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: holderController,
                  decoration: const InputDecoration(
                    labelText: 'Card Holder / Account Title *',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: cardNumController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Card Number',
                    prefixIcon: const Icon(Icons.credit_card),
                    hintText: '1234 5678 9012 3456',
                    suffixText: selectedCardBrand,
                  ),
                  onChanged: (val) {
                    if (val.trim().isNotEmpty) {
                      final detected = _detectCardBrand(val);
                      setSheetState(() => selectedCardBrand = detected);
                    }
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: expiryController,
                        decoration: const InputDecoration(
                          labelText: 'Expiry (MM/YY)',
                          hintText: '12/28',
                          prefixIcon: Icon(Icons.calendar_today),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: cvvController,
                        keyboardType: TextInputType.number,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'CVV',
                          prefixIcon: Icon(Icons.lock),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: accountController,
                  decoration: const InputDecoration(
                    labelText: 'Account Number / IBAN',
                    prefixIcon: Icon(Icons.numbers),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: userController,
                  decoration: const InputDecoration(
                    labelText: 'Online Banking Username',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Online Banking Password (Encrypted)',
                    prefixIcon: Icon(Icons.password),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Balance / Stored Amount (Optional)',
                    prefixIcon: Icon(Icons.attach_money),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Card Gradient Theme:'),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: List.generate(_cardGradients.length, (idx) {
                    final isSel = colorIdx == idx;
                    return GestureDetector(
                      onTap: () => setSheetState(() => colorIdx = idx),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: _cardGradients[idx]),
                          shape: BoxShape.circle,
                          border: isSel
                              ? Border.all(color: Colors.white, width: 3)
                              : null,
                          boxShadow: isSel
                              ? [const BoxShadow(color: Colors.black45, blurRadius: 4)]
                              : null,
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: () async {
                      if (bankController.text.trim().isEmpty) return;
                      await VaultService.instance.addRecord(
                        title: titleController.text.trim(),
                        bankName: bankController.text.trim(),
                        cardHolderName: holderController.text.trim(),
                        rawCardNumber: cardNumController.text.trim(),
                        expiryDate: expiryController.text.trim(),
                        rawCvv: cvvController.text.trim(),
                        accountNumber: accountController.text.trim(),
                        username: userController.text.trim(),
                        rawPassword: passController.text.trim(),
                        amount: amountController.text.trim(),
                        notes: notesController.text.trim(),
                        cardColorIndex: colorIdx,
                        cardType: selectedCardType,
                        cardBrand: selectedCardBrand,
                      );
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                      }
                      _loadRecords();
                    },
                    child: const Text('Save Encrypted Record'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAtmCard(FinancialRecord record) {
    final colors = _cardGradients[record.cardColorIndex % _cardGradients.length];
    final isRevealed = _revealedRecords.contains(record.id);

    final rawCard = isRevealed
        ? VaultService.instance.decrypt(record.encryptedCardNumber)
        : record.maskedCardNumber;
    final rawCvv = isRevealed
        ? VaultService.instance.decrypt(record.encryptedCvv)
        : (record.encryptedCvv.isNotEmpty ? '•••' : '');
    final rawPassword = isRevealed
        ? VaultService.instance.decrypt(record.encryptedPassword)
        : (record.encryptedPassword.isNotEmpty ? '••••••••' : '');

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.4),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Bank Name + Card Brand / Type + Contactless
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    record.bankName.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${record.cardBrand.toUpperCase()} ${record.cardType.toUpperCase()}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.contactless, color: Colors.white70, size: 24),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Chip
            Container(
              width: 44,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFFD4AF37),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.amber.shade200, width: 1),
              ),
              child: const Center(
                child: Icon(Icons.memory, color: Colors.black54, size: 22),
              ),
            ),
            const SizedBox(height: 16),

            // Card Number + Eye Toggle
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _copyToClipboard(rawCard, 'Card Number'),
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        rawCard.isNotEmpty ? rawCard : '•••• •••• •••• ••••',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          letterSpacing: 2.2,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    isRevealed ? Icons.visibility_off : Icons.visibility,
                    color: Colors.white70,
                    size: 20,
                  ),
                  tooltip: isRevealed ? 'Hide Details' : 'Reveal Sensitive Numbers',
                  onPressed: () {
                    setState(() {
                      if (isRevealed) {
                        _revealedRecords.remove(record.id);
                      } else {
                        _revealedRecords.add(record.id);
                      }
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Card Holder, Expiry, CVV
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'CARD HOLDER',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 9,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        record.cardHolderName.isNotEmpty
                            ? record.cardHolderName.toUpperCase()
                            : 'ACCOUNT HOLDER',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (record.expiryDate.isNotEmpty) ...[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'EXPIRES',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 9,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        record.expiryDate,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 16),
                ],
                if (rawCvv.isNotEmpty) ...[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'CVV',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 9,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        rawCvv,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),

            if (record.accountNumber.isNotEmpty || record.username.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Divider(color: Colors.white24, height: 1),
              const SizedBox(height: 10),
              if (record.accountNumber.isNotEmpty)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Account: ${record.accountNumber}',
                        style: const TextStyle(color: Colors.white70, fontSize: 11)),
                    IconButton(
                      icon: const Icon(Icons.copy, size: 14, color: Colors.white60),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => _copyToClipboard(record.accountNumber, 'Account Number'),
                    ),
                  ],
                ),
              if (record.username.isNotEmpty) ...[
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('User: ${record.username} | Pass: $rawPassword',
                        style: const TextStyle(color: Colors.white70, fontSize: 11)),
                    if (isRevealed && rawPassword.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.copy, size: 14, color: Colors.white60),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => _copyToClipboard(rawPassword, 'Password'),
                      ),
                  ],
                ),
              ],
            ],

            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18, color: Colors.white60),
                  tooltip: 'Delete Card',
                  onPressed: () async {
                    await VaultService.instance.deleteRecord(record.id);
                    _loadRecords();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!_isVaultUnlocked) {
      return Scaffold(
        appBar: AppBar(title: const Text('Bank Vault')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_rounded, size: 72, color: Colors.amber),
              const SizedBox(height: 16),
              const Text(
                'Bank Vault is Locked',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text('Biometric or PIN verification is required.'),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _promptUnlock,
                icon: const Icon(Icons.fingerprint),
                label: const Text('Unlock Bank Vault'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bank & Financial Vault'),
        actions: [
          IconButton(
            icon: const Icon(Icons.lock_outline),
            tooltip: 'Lock Vault Now',
            onPressed: () {
              setState(() => _isVaultUnlocked = false);
            },
          ),
        ],
      ),
      body: _records.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 64,
                    color: Theme.of(context).dividerColor,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No financial cards saved yet',
                    style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _showAddRecordDialog,
                    icon: const Icon(Icons.add),
                    label: const Text('Add Bank / ATM Card'),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _records.length,
              itemBuilder: (ctx, idx) => _buildAtmCard(_records[idx]),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddRecordDialog,
        icon: const Icon(Icons.add_card),
        label: const Text('Add Card / Account'),
      ),
    );
  }
}
