import '../../../core/utils/date_format.dart';
import '../../../core/utils/date_iso.dart';
import '../../../domain/entities/diary_entry.dart';

/// Detected language for Safina query & response alignment.
enum SafinaLanguage {
  english,
  urdu,
  romanUrdu,
}

/// Structured result of parsing a local calendar date reference from a user's
/// question in English, Urdu script, or Roman Urdu.
class ParsedDateQuery {
  const ParsedDateQuery({
    required this.month,
    required this.day,
    required this.language,
    this.year,
    this.isAmbiguousYear = true,
  });

  final int month;
  final int day;
  final int? year;
  final bool isAmbiguousYear;
  final SafinaLanguage language;

  bool matchesLocalDate(DateTime date) {
    if (date.month != month || date.day != day) return false;
    if (year != null && date.year != year) return false;
    return true;
  }

  String formattedLabel() {
    final sample = DateTime(year ?? 2026, month, day);
    if (year != null) return DiaryDateFormat.longDate(sample);
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[month - 1]} $day';
  }
}

/// Deterministic local date & language resolver running BEFORE semantic ranking
/// so queries like:
/// - "میں نے آٹھ نومبر کو کیا لکھا تھا؟"
/// - "Maine 8 November ko kya likha tha?"
/// - "What did I write on November 8?"
/// reliably find every authorized entry on that date across languages & years.
abstract final class SafinaDateQueryParser {
  static const Map<String, int> _monthTokens = {
    // English full & abbreviated
    'january': 1, 'jan': 1,
    'february': 2, 'feb': 2,
    'march': 3, 'mar': 3,
    'april': 4, 'apr': 4,
    'may': 5,
    'june': 6, 'jun': 6,
    'july': 7, 'jul': 7,
    'august': 8, 'aug': 8,
    'september': 9, 'sept': 9, 'sep': 9,
    'october': 10, 'oct': 10,
    'november': 11, 'nov': 11, 'novembar': 11, 'navambar': 11,
    'december': 12, 'dec': 12, 'disambar': 12,
    // Urdu / Arabic script months
    'جنوری': 1,
    'فروری': 2,
    'مارچ': 3,
    'اپریل': 4,
    'مئی': 5,
    'جون': 6,
    'جولائی': 7,
    'اگست': 8,
    'ستمبر': 9,
    'اکتوبر': 10,
    'نومبر': 11,
    'دسمبر': 12,
  };

  static const Map<String, int> _wordNumbers = {
    // English cardinals & ordinals 1..31
    'one': 1, 'first': 1,
    'two': 2, 'second': 2,
    'three': 3, 'third': 3,
    'four': 4, 'fourth': 4,
    'five': 5, 'fifth': 5,
    'six': 6, 'sixth': 6,
    'seven': 7, 'seventh': 7,
    'eight': 8, 'eighth': 8,
    'nine': 9, 'ninth': 9,
    'ten': 10, 'tenth': 10,
    'eleven': 11, 'eleventh': 11,
    'twelve': 12, 'twelfth': 12,
    'thirteen': 13, 'thirteenth': 13,
    'fourteen': 14, 'fourteenth': 14,
    'fifteen': 15, 'fifteenth': 15,
    'sixteen': 16, 'sixteenth': 16,
    'seventeen': 17, 'seventeenth': 17,
    'eighteen': 18, 'eighteenth': 18,
    'nineteen': 19, 'nineteenth': 19,
    'twenty': 20, 'twentieth': 20,
    'twenty-one': 21, 'twenty-first': 21,
    'twenty-two': 22, 'twenty-second': 22,
    'twenty-three': 23, 'twenty-third': 23,
    'twenty-four': 24, 'twenty-fourth': 24,
    'twenty-five': 25, 'twenty-fifth': 25,
    'twenty-six': 26, 'twenty-sixth': 26,
    'twenty-seven': 27, 'twenty-seventh': 27,
    'twenty-eight': 28, 'twenty-eighth': 28,
    'twenty-nine': 29, 'twenty-ninth': 29,
    'thirty': 30, 'thirtieth': 30,
    'thirty-one': 31, 'thirty-first': 31,
    // Urdu script day words 1..31
    'یکم': 1, 'پہلی': 1, 'ایک': 1,
    'دو': 2, 'دوسری': 2,
    'تین': 3, 'تیسری': 3,
    'چار': 4, 'چوتھی': 4,
    'پانچ': 5, 'پانچویں': 5,
    'چھ': 6, 'چھے': 6, 'چھٹی': 6,
    'سات': 7, 'ساتویں': 7,
    'آٹھ': 8, 'اٹھ': 8, 'آٹھویں': 8,
    'نو': 9, 'نویں': 9,
    'دس': 10, 'دسویں': 10,
    'گیارہ': 11, 'گیارہویں': 11,
    'بارہ': 12, 'بارہویں': 12,
    'تیرہ': 13,
    'چودہ': 14,
    'پندرہ': 15,
    'سولہ': 16,
    'سترہ': 17,
    'اٹھارہ': 18,
    'انیس': 19,
    'بیس': 20,
    'اکیس': 21,
    'بائیس': 22,
    'تئیس': 23,
    'چوبیس': 24,
    'پچیس': 25,
    'چھبیس': 26,
    'ستائیس': 27,
    'اٹھائیس': 28,
    'انتیس': 29,
    'تیس': 30,
    'اکتیس': 31,
    // Roman Urdu day words
    'yakum': 1, 'pehli': 1, 'ek': 1, 'aik': 1,
    'do': 2, 'teen': 3, 'char': 4, 'chaar': 4,
    'paanch': 5, 'panch': 5, 'chhe': 6, 'che': 6,
    'saat': 7, 'aath': 8, 'ath': 8, 'aathween': 8,
    'nau': 9, 'das': 10, 'gyarah': 11, 'barah': 12,
    'terah': 13, 'chaudah': 14, 'pandrah': 15, 'solah': 16,
    'satrah': 17, 'atharah': 18, 'unnees': 19, 'bees': 20,
    'ikkees': 21, 'baees': 22, 'taees': 23, 'chaubees': 24,
    'pachees': 25, 'chabbees': 26, 'sataees': 27, 'athaees': 28,
    'untees': 29, 'tees': 30, 'iktees': 31,
  };

  /// Detects Urdu script vs Roman Urdu vs English.
  static SafinaLanguage detectLanguage(String query) {
    if (RegExp(r'[\u0600-\u06FF\u0750-\u077F]').hasMatch(query)) {
      return SafinaLanguage.urdu;
    }
    final lower = query.toLowerCase();
    final romanMarkers = RegExp(
      r'\b(maine|main\s+ne|mene|kya|likha|likhi|tha|thi|the|ko|aaj|kal|meri|mera|mere|yaad|tareekh|tarikh|din|batao|bataiye|kab|kahan)\b',
    );
    if (romanMarkers.hasMatch(lower)) {
      return SafinaLanguage.romanUrdu;
    }
    return SafinaLanguage.english;
  }

  /// Normalizes Urdu/Arabic-Indic numerals (`۰۱۲۳۴۵۶۷۸۹` & `٠١٢٣٤٥٦٧٨٩`) to ASCII digits.
  static String normalizeDigits(String input) {
    const urdu = '۰۱۲۳۴۵۶۷۸۹';
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    final buf = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final uIdx = urdu.indexOf(ch);
      if (uIdx >= 0) {
        buf.write(uIdx);
        continue;
      }
      final aIdx = arabic.indexOf(ch);
      if (aIdx >= 0) {
        buf.write(aIdx);
        continue;
      }
      buf.write(ch);
    }
    return buf.toString();
  }

  /// Attempts to parse a local calendar date from [query]. Returns `null` if the
  /// message does not reference a specific date.
  static ParsedDateQuery? parse(String query, {DateTime? now}) {
    final clock = now ?? DateTime.now();
    final lang = detectLanguage(query);
    final normalized = normalizeDigits(query).trim();
    final lower = normalized.toLowerCase();

    // 1. ISO date YYYY-MM-DD
    final isoMatch = RegExp(r'\b(19\d{2}|20\d{2})[-/.](\d{1,2})[-/.](\d{1,2})\b')
        .firstMatch(lower);
    if (isoMatch != null) {
      final y = int.parse(isoMatch.group(1)!);
      final m = int.parse(isoMatch.group(2)!);
      final d = int.parse(isoMatch.group(3)!);
      if (_isValidDay(m, d)) {
        return ParsedDateQuery(
          year: y,
          month: m,
          day: d,
          isAmbiguousYear: false,
          language: lang,
        );
      }
    }

    // 2. Relative day keywords: today / yesterday
    if (RegExp(r'\b(today|aaj)\b').hasMatch(lower) || normalized.contains('آج')) {
      return ParsedDateQuery(
        year: clock.year,
        month: clock.month,
        day: clock.day,
        isAmbiguousYear: false,
        language: lang,
      );
    }
    if (RegExp(r'\b(yesterday)\b').hasMatch(lower) ||
        normalized.contains('گزشتہ کل') ||
        normalized.contains('کل کا')) {
      final yest = clock.subtract(const Duration(days: 1));
      return ParsedDateQuery(
        year: yest.year,
        month: yest.month,
        day: yest.day,
        isAmbiguousYear: false,
        language: lang,
      );
    }

    // 3. Tokenize preserving Urdu/Arabic + Latin words & numbers
    final cleaned = lower
        .replaceAll(RegExp(r'[^\w\u0600-\u06FF\-\s/]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final tokens = cleaned.isEmpty ? const <String>[] : cleaned.split(' ');

    int? foundMonth;
    int monthIdx = -1;
    for (var i = 0; i < tokens.length; i++) {
      final m = _monthTokens[tokens[i]];
      if (m != null) {
        foundMonth = m;
        monthIdx = i;
        break;
      }
    }

    if (foundMonth != null) {
      int? foundDay;
      int? foundYear;

      // Search tokens near the month first (prev 3 tokens, next 3 tokens)
      final neighborIndices = <int>[
        for (var offset = 1; offset <= 3; offset++) ...[
          if (monthIdx - offset >= 0) monthIdx - offset,
          if (monthIdx + offset < tokens.length) monthIdx + offset,
        ],
      ];

      for (final idx in neighborIndices) {
        final rawTok = tokens[idx];
        final yearCandidate = _parseYearToken(rawTok);
        if (yearCandidate != null) {
          foundYear ??= yearCandidate;
          continue;
        }
        final dayCandidate = _parseDayToken(rawTok);
        if (dayCandidate != null && foundDay == null) {
          foundDay = dayCandidate;
        }
      }

      // Also scan any remaining token for an explicit 4-digit year
      if (foundYear == null) {
        for (final tok in tokens) {
          final y = _parseYearToken(tok);
          if (y != null) {
            foundYear = y;
            break;
          }
        }
      }

      if (foundDay != null && _isValidDay(foundMonth, foundDay)) {
        return ParsedDateQuery(
          year: foundYear,
          month: foundMonth,
          day: foundDay,
          isAmbiguousYear: foundYear == null,
          language: lang,
        );
      }
    }

    return null;
  }

  static int? _parseYearToken(String tok) {
    final m = RegExp(r'^(19\d{2}|20\d{2})$').firstMatch(tok);
    if (m != null) return int.tryParse(m.group(1)!);
    return null;
  }

  static int? _parseDayToken(String tok) {
    final stripped = tok.replaceAll(RegExp(r'(st|nd|rd|th)$'), '');
    final numVal = int.tryParse(stripped);
    if (numVal != null && numVal >= 1 && numVal <= 31) return numVal;
    return _wordNumbers[tok] ?? _wordNumbers[stripped];
  }

  static bool _isValidDay(int month, int day) {
    if (month < 1 || month > 12 || day < 1 || day > 31) return false;
    const maxDays = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    return day <= maxDays[month - 1];
  }

  /// Strips encrypted/locked inline embed placeholders so Safina NEVER leaks
  /// locked content in excerpts.
  static String safeExcerpt(String raw, {int maxChars = 220}) {
    var cleaned = raw
        .replaceAll(RegExp(r'\[LOCKED[^\]]*\]', caseSensitive: false), '[Protected passage]')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.length > maxChars) {
      cleaned = '${cleaned.substring(0, maxChars).trimRight()}…';
    }
    return cleaned;
  }

  /// Builds a deterministic, grounded local response in the user's exact
  /// language when offline or answering a direct date lookup.
  static String formatLocalDateResponse({
    required ParsedDateQuery parsed,
    required List<DiaryEntry> matches,
    bool memoryDisabled = false,
  }) {
    final label = parsed.formattedLabel();
    if (memoryDisabled) {
      return switch (parsed.language) {
        SafinaLanguage.urdu =>
          'اس وقت سفینہ کی ڈائری میموری بند ہے، اس لیے میں آپ کی ڈائری کی تحریریں نہیں پڑھ سکتی۔ اگر آپ چاہیں تو اوپر میموری موڈ تبدیل کر سکتے ہیں۔',
        SafinaLanguage.romanUrdu =>
          'Is waqt Safina ki diary memory band hai, is liye main aap ki diary entries nahi dekh sakti. Aap upar Memory Mode badal kar ijazat de sakte hain.',
        SafinaLanguage.english =>
          'Diary memory access is currently disabled for this mode, so I cannot read your diary entries. You can enable Selected Diaries in Memory settings anytime.',
      };
    }

    if (matches.isEmpty) {
      return switch (parsed.language) {
        SafinaLanguage.urdu =>
          'مجھے $label کے دن آپ کی مجاز ڈائری میں کوئی تحریر نہیں ملی۔',
        SafinaLanguage.romanUrdu =>
          'Mujhe $label ko aap ki diary mein koi entry nahi mili.',
        SafinaLanguage.english =>
          'I couldn\'t find any diary entry on $label in your permitted diaries.',
      };
    }

    final years = matches.map((e) => e.entryDate.year).toSet();
    final buf = StringBuffer();
    switch (parsed.language) {
      case SafinaLanguage.urdu:
        buf.writeln(
          years.length > 1
              ? '$label کی تاریخ پر ایک سے زیادہ سالوں میں یہ تحریریں ملیں:'
              : '$label کو آپ نے یہ لکھا تھا:',
        );
      case SafinaLanguage.romanUrdu:
        buf.writeln(
          years.length > 1
              ? '$label par ek se zyada saalon mein yeh entries mili hain:'
              : '$label ko aap ne yeh likha tha:',
        );
      case SafinaLanguage.english:
        buf.writeln(
          years.length > 1
              ? 'I found entries on $label across multiple years:'
              : 'Here is what you wrote on $label:',
        );
    }

    for (final entry in matches) {
      final dateStr = DateIso.format(entry.entryDate);
      final title = (entry.title?.trim().isNotEmpty ?? false)
          ? entry.title!.trim()
          : 'Untitled';
      final excerpt = safeExcerpt(entry.content);
      buf.writeln('');
      buf.writeln('- $dateStr | $title');
      if (excerpt.isNotEmpty) {
        buf.writeln('"$excerpt"');
      }
    }

    if (years.length > 1) {
      buf.writeln('');
      switch (parsed.language) {
        case SafinaLanguage.urdu:
          buf.writeln(
            'یہ تحریریں مختلف سالوں کی ہیں۔ اگر آپ کسی خاص سال کی تحریر پر مزید بات کرنا چاہیں تو سال بتا دیں۔',
          );
        case SafinaLanguage.romanUrdu:
          buf.writeln(
            'Yeh entries mukhtalif saalon ki hain. Agar aap kisi khaas saal par focus karna chahein to saal bata dein.',
          );
        case SafinaLanguage.english:
          buf.writeln(
            'Because these records come from different years, let me know which year you would like to focus on if they reflect different moments.',
          );
      }
    }

    return buf.toString().trim();
  }
}
