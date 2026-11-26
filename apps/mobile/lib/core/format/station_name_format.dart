String formatKoreanStationName(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty || trimmed.endsWith('역')) {
    return trimmed;
  }
  return '$trimmed역';
}
