import 'dart:math' as math;

/// Cosine similarity for embedding vectors (pure, testable).
abstract final class VectorMath {
  /// Returns the cosine similarity between [a] and [b]
  /// (1.0 = identical direction, 0.0 = orthogonal, -1.0 = opposite).
  /// Returns 0.0 for length mismatches or zero vectors.
  static double cosineSimilarity(List<double> a, List<double> b) {
    if (a.length != b.length || a.isEmpty) return 0.0;

    var dotProduct = 0.0;
    var normA = 0.0;
    var normB = 0.0;

    for (var i = 0; i < a.length; i++) {
      dotProduct += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }

    if (normA == 0.0 || normB == 0.0) return 0.0;
    return dotProduct / (math.sqrt(normA) * math.sqrt(normB));
  }
}
