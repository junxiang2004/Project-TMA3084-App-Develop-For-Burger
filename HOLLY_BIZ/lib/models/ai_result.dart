class AiResult {
  final String summary;
  final List<String> findings;
  final List<String> recommendations;
  final DateTime generatedAt;
  final List<String> sources;
  const AiResult({
    required this.summary,
    required this.findings,
    required this.recommendations,
    required this.generatedAt,
    this.sources = const [],
  });

  factory AiResult.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'];
    final findings = json['findings'];
    final recommendations = json['recommendations'];
    final date = json['generatedAt'];
    final sources = json['sources'] ?? const <String>[];
    if (summary is! String ||
        summary.trim().isEmpty ||
        findings is! List ||
        findings.any((item) => item is! String) ||
        recommendations is! List ||
        recommendations.any((item) => item is! String) ||
        sources is! List ||
        sources.any((item) => item is! String) ||
        date is! String ||
        DateTime.tryParse(date) == null) {
      throw const FormatException('Invalid AI response.');
    }
    return AiResult(
      summary: summary,
      findings: List<String>.from(findings),
      recommendations: List<String>.from(recommendations),
      generatedAt: DateTime.parse(date),
      sources: List<String>.from(sources),
    );
  }
}
