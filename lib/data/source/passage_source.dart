import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/passage.dart';

/// Where fresh passages come from.
///
/// In this demo the only implementation reads a bundled asset, which stands in
/// for a content API. A real app would implement this interface against HTTP
/// and the repository below would not change.
abstract class PassageSource {
  Future<List<Passage>> fetchPassages();
}

/// Reads `assets/data/passages.json` from the app bundle.
class AssetPassageSource implements PassageSource {
  AssetPassageSource({this._bundle, this.assetPath = defaultAssetPath});

  static const String defaultAssetPath = 'assets/data/passages.json';

  final AssetBundle? _bundle;
  final String assetPath;

  @override
  Future<List<Passage>> fetchPassages() async {
    final raw = await (_bundle ?? rootBundle).loadString(assetPath);
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('passages.json must contain a JSON object.');
    }
    final entries = decoded['passages'];
    if (entries is! List || entries.isEmpty) {
      throw const FormatException(
        'passages.json needs a non-empty "passages" list.',
      );
    }
    return entries.map((entry) {
      if (entry is! Map<String, dynamic>) {
        throw const FormatException('Each passage must be a JSON object.');
      }
      return Passage.fromJson(entry);
    }).toList(growable: false);
  }
}
