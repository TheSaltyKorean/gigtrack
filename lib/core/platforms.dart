class Platform {
  const Platform(this.key, this.label, {this.builtIn = false});

  final String key;
  final String label;
  final bool builtIn;

  Map<String, Object> toJson() => {'key': key, 'label': label};

  static Platform fromJson(Map<String, dynamic> j) =>
      Platform(j['key'] as String, j['label'] as String);
}

const defaultPlatforms = [
  Platform('uber', 'Uber', builtIn: true),
  Platform('lyft', 'Lyft', builtIn: true),
  Platform('favor', 'Favor', builtIn: true),
];

/// Lowercase, alphanumeric key for a custom platform name ("Door Dash" -> "doordash").
String platformKey(String label) =>
    label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
