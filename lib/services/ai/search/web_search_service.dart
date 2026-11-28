import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Single live web search result item.
class WebSearchResult {
  const WebSearchResult({
    required this.title,
    required this.snippet,
    required this.url,
  });

  final String title;
  final String snippet;
  final String url;
}

/// Lightweight, API-key-free live web search service so any AI provider
/// (Gemini, Groq, OpenRouter, NVIDIA, OpenAI) can answer real-world queries.
class WebSearchService {
  WebSearchService._();
  static final WebSearchService instance = WebSearchService._();

  Future<List<WebSearchResult>> search(String query, {int maxResults = 5}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final results = <WebSearchResult>[];

    // 1. Try DuckDuckGo HTML search for rich live web results (poems, YouTube, articles, etc.)
    try {
      final uri = Uri.https('html.duckduckgo.com', '/html/', {'q': trimmed});
      final res = await http
          .get(
            uri,
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/120.0 Mobile Safari/537.36',
            },
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200 && res.body.isNotEmpty) {
        results.addAll(_parseDuckDuckGoHtml(res.body, maxResults: maxResults));
      }
    } catch (e) {
      debugPrint('[WebSearchService] DDG HTML warning: $e');
    }

    // 2. Fallback / supplement with DuckDuckGo Instant Answer JSON API
    if (results.isEmpty) {
      try {
        final uri = Uri.https('api.duckduckgo.com', '/', {
          'q': trimmed,
          'format': 'json',
          'no_html': '1',
          'skip_disambig': '1',
        });
        final res = await http.get(uri).timeout(const Duration(seconds: 6));
        if (res.statusCode == 200 && res.body.isNotEmpty) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final abstractText = (data['AbstractText'] as String?)?.trim() ?? '';
          final abstractUrl = (data['AbstractURL'] as String?)?.trim() ?? '';
          final heading = (data['Heading'] as String?)?.trim() ?? trimmed;
          if (abstractText.isNotEmpty) {
            results.add(
              WebSearchResult(
                title: heading,
                snippet: abstractText,
                url: abstractUrl,
              ),
            );
          }
          final related = data['RelatedTopics'] as List<dynamic>? ?? const [];
          for (final item in related) {
            if (results.length >= maxResults) break;
            if (item is Map<String, dynamic>) {
              final text = (item['Text'] as String?)?.trim() ?? '';
              final url = (item['FirstURL'] as String?)?.trim() ?? '';
              if (text.isNotEmpty) {
                results.add(
                  WebSearchResult(
                    title: text.split(' - ').first,
                    snippet: text,
                    url: url,
                  ),
                );
              }
            }
          }
        }
      } catch (e) {
        debugPrint('[WebSearchService] DDG Instant Answer warning: $e');
      }
    }

    return results.take(maxResults).toList();
  }

  String formatForPrompt(List<WebSearchResult> results) {
    if (results.isEmpty) return '';
    final buf = StringBuffer();
    for (var i = 0; i < results.length; i++) {
      final r = results[i];
      buf.writeln('${i + 1}. ${r.title}');
      if (r.snippet.isNotEmpty) buf.writeln('   ${r.snippet}');
      if (r.url.isNotEmpty) buf.writeln('   Link: ${r.url}');
    }
    return buf.toString().trim();
  }

  List<WebSearchResult> _parseDuckDuckGoHtml(
    String html, {
    required int maxResults,
  }) {
    final results = <WebSearchResult>[];
    final linkRegex = RegExp(
      r'<a[^>]*class="result__a"[^>]*href="([^"]*)"[^>]*>([\s\S]*?)</a>',
      caseSensitive: false,
    );
    final snippetRegex = RegExp(
      r'class="result__snippet"[^>]*>([\s\S]*?)</(?:a|div|span)>',
      caseSensitive: false,
    );

    final linkMatches = linkRegex.allMatches(html).toList();
    final snippetMatches = snippetRegex.allMatches(html).toList();

    for (var i = 0; i < linkMatches.length && results.length < maxResults; i++) {
      final rawHref = linkMatches[i].group(1) ?? '';
      final rawTitle = linkMatches[i].group(2) ?? '';
      final rawSnippet =
          i < snippetMatches.length ? (snippetMatches[i].group(1) ?? '') : '';

      final title = _stripHtml(rawTitle);
      final snippet = _stripHtml(rawSnippet);
      final url = _extractTargetUrl(rawHref);

      if (title.isNotEmpty) {
        results.add(WebSearchResult(title: title, snippet: snippet, url: url));
      }
    }
    return results;
  }

  String _extractTargetUrl(String href) {
    final decoded = href.replaceAll('&amp;', '&');
    final parsed = Uri.tryParse(
      decoded.startsWith('//') ? 'https:$decoded' : decoded,
    );
    final uddg = parsed?.queryParameters['uddg'];
    if (uddg != null && uddg.isNotEmpty) return uddg;
    return decoded;
  }

  String _stripHtml(String input) {
    return input
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#x27;', "'")
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}

