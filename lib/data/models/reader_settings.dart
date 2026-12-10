/// Reader preferences, persisted as key/value rows in the local database.
class ReaderSettings {
  const ReaderSettings({
    this.fontSize = defaultFontSize,
    this.darkMode = false,
  });

  factory ReaderSettings.fromStorage(Map<String, String> values) {
    final storedSize = double.tryParse(values[fontSizeKey] ?? '');
    return ReaderSettings(
      fontSize: storedSize == null
          ? defaultFontSize
          : storedSize.clamp(minFontSize, maxFontSize).toDouble(),
      darkMode: values[darkModeKey] == '1',
    );
  }

  static const String fontSizeKey = 'font_size';
  static const String darkModeKey = 'dark_mode';

  static const double defaultFontSize = 22;
  static const double minFontSize = 16;
  static const double maxFontSize = 34;
  static const double fontSizeStep = 2;

  final double fontSize;
  final bool darkMode;

  bool get canIncreaseFontSize => fontSize < maxFontSize;
  bool get canDecreaseFontSize => fontSize > minFontSize;

  ReaderSettings copyWith({double? fontSize, bool? darkMode}) => ReaderSettings(
    fontSize: fontSize ?? this.fontSize,
    darkMode: darkMode ?? this.darkMode,
  );

  ReaderSettings withLargerFont() => copyWith(
    fontSize: (fontSize + fontSizeStep).clamp(minFontSize, maxFontSize).toDouble(),
  );

  ReaderSettings withSmallerFont() => copyWith(
    fontSize: (fontSize - fontSizeStep).clamp(minFontSize, maxFontSize).toDouble(),
  );

  ReaderSettings withToggledTheme() => copyWith(darkMode: !darkMode);

  Map<String, String> toStorage() => <String, String>{
    fontSizeKey: fontSize.toString(),
    darkModeKey: darkMode ? '1' : '0',
  };
}
