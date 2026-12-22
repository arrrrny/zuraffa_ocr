// dart format width=80
part of 'ocr_request.dart';

// ignore_for_file: type=lint
final class OcrRequest implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const OcrRequest({
    required this.imageBytes,
    required this.languages,
    required this.fast,
  });

  OcrRequest.fromTrusted({
    required List<int> imageBytes,
    required List<String> languages,
    required this.fast,
  }) : imageBytes = List<int>.unmodifiable(imageBytes),
       languages = List<String>.unmodifiable(languages);

  final List<int> imageBytes;

  final List<String> languages;

  final bool fast;

  static const OcrRequestLenses lenses = OcrRequestLenses();

  static const ZorphyValueDescriptor<OcrRequest> descriptor =
      _OcrRequestDescriptor._();

  static const String imageBytesPointer = '/imageBytes';

  static const String languagesPointer = '/languages';

  static const String fastPointer = '/fast';

  OcrRequestCopyWith get copyWith => _OcrRequestCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is OcrRequest &&
        ZorphyCollections.equals(this.imageBytes, other.imageBytes) &&
        ZorphyCollections.equals(this.languages, other.languages) &&
        this.fast == other.fast;
  }

  @override
  int get hashCode => Object.hashAll([
    ZorphyCollections.hash(imageBytes),
    ZorphyCollections.hash(languages),
    fast,
  ]);

  @override
  String toString() =>
      'OcrRequest(imageBytes: ${imageBytes}, languages: ${languages}, fast: ${fast})';

  static ZorphyBoundaryResult<OcrRequest> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<OcrRequest>(
        targetType: 'OcrRequest',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{'imageBytes', 'languages', 'fast'}.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_imageBytes = rawMap['imageBytes'];
    List<int>? _imageBytes;
    final list_imageBytes = _boundaryList(
      raw_imageBytes,
      imageBytesPointer,
      violations,
    );
    if (list_imageBytes != null) {
      final decoded_imageBytes = <int>[];
      for (var i = 0; i < list_imageBytes.length; i++) {
        final path_imageBytes = imageBytesPointer + '[$i]';
        final element_imageBytes = _boundaryAs<int>(
          list_imageBytes[i],
          path_imageBytes,
          violations,
        );
        if (element_imageBytes != null) {
          decoded_imageBytes.add(element_imageBytes);
        }
      }
      _imageBytes = decoded_imageBytes;
    }
    final Object? raw_languages = rawMap['languages'];
    List<String>? _languages;
    final list_languages = _boundaryList(
      raw_languages,
      languagesPointer,
      violations,
    );
    if (list_languages != null) {
      final decoded_languages = <String>[];
      for (var i = 0; i < list_languages.length; i++) {
        final path_languages = languagesPointer + '[$i]';
        final element_languages = _boundaryAs<String>(
          list_languages[i],
          path_languages,
          violations,
        );
        if (element_languages != null) {
          decoded_languages.add(element_languages);
        }
      }
      _languages = decoded_languages;
    }
    final Object? raw_fast = rawMap['fast'];
    final bool? _fast = _boundaryAs<bool>(raw_fast, fastPointer, violations);
    if (violations.isNotEmpty) {
      return BoundaryErr<OcrRequest>(
        targetType: 'OcrRequest',
        violations: violations,
      );
    }
    return BoundaryOk<OcrRequest>(
      OcrRequest.fromTrusted(
        imageBytes: _imageBytes!,
        languages: _languages!,
        fast: _fast!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding OcrRequest',
      );
    }
    final map = <String, Object?>{};
    map['imageBytes'] = this.imageBytes;
    map['languages'] = this.languages;
    map['fast'] = this.fast;
    return map;
  }

  static ZorphyBoundaryResult<OcrRequest> fromJson(Map<String, dynamic> json) {
    return OcrRequest.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [OcrRequest].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<OcrRequest, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      imageBytesPointer => ZorphyLens<OcrRequest, Object?>(
        path: imageBytesPointer,
        get: (root) => root.imageBytes,
        set: (root, value) => root.copyWith(imageBytes: value as List<int>),
      ),
      languagesPointer => ZorphyLens<OcrRequest, Object?>(
        path: languagesPointer,
        get: (root) => root.languages,
        set: (root, value) => root.copyWith(languages: value as List<String>),
      ),
      fastPointer => ZorphyLens<OcrRequest, Object?>(
        path: fastPointer,
        get: (root) => root.fast,
        set: (root, value) => root.copyWith(fast: value as bool),
      ),
      _ => null,
    };
  }
}

abstract interface class OcrRequestCopyWith {
  OcrRequest call({List<int>? imageBytes, List<String>? languages, bool? fast});
}

final class _OcrRequestCopyWith implements OcrRequestCopyWith {
  const _OcrRequestCopyWith(this._value);

  final OcrRequest _value;

  @override
  OcrRequest call({Object? imageBytes, Object? languages, Object? fast}) {
    _value;
    return OcrRequest.fromTrusted(
      imageBytes: imageBytes == null
          ? _value.imageBytes
          : imageBytes as List<int>,
      languages: languages == null
          ? _value.languages
          : languages as List<String>,
      fast: fast == null ? _value.fast : fast as bool,
    );
  }
}

class OcrRequestMockData {
  OcrRequestMockData._();

  static OcrRequest single({int seed = 0, int depth = 0}) {
    return OcrRequest.fromTrusted(
      imageBytes: [seed % 97 + 504],
      languages: ['languages-${seed}'],
      fast: seed.isEven,
    );
  }

  static OcrRequest? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<OcrRequest> list({int count = 10}) {
    return List<OcrRequest>.generate(count, (index) => single(seed: index));
  }
}

String _boundaryDescribe(Object? value) {
  if (value == null) {
    return 'null';
  }
  final text = value.toString();
  final clipped = text.length > 60 ? '${text.substring(0, 60)}…' : text;
  return '${value.runtimeType} ("$clipped")';
}

T? _boundaryAs<T>(Object? value, String path, List<FieldViolation> violations) {
  if (value is T) {
    return value;
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: '$T',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

List<Object?>? _boundaryList(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is List<Object?>) {
    return value;
  }
  if (value is List) {
    return List<Object?>.of(value);
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'List<Object?>',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

/// Typed lenses over [OcrRequest] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `OcrRequest.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class OcrRequestLenses {
  const OcrRequestLenses();

  ZorphyLens<OcrRequest, List<int>> get imageBytes =>
      const ZorphyLens<OcrRequest, List<int>>(
        path: OcrRequest.imageBytesPointer,
        get: _getImageBytes,
        set: _setImageBytes,
      );

  static List<int> _getImageBytes(OcrRequest root) => root.imageBytes;

  static OcrRequest _setImageBytes(OcrRequest root, List<int> value) =>
      root.copyWith(imageBytes: value);

  ZorphyLens<OcrRequest, List<String>> get languages =>
      const ZorphyLens<OcrRequest, List<String>>(
        path: OcrRequest.languagesPointer,
        get: _getLanguages,
        set: _setLanguages,
      );

  static List<String> _getLanguages(OcrRequest root) => root.languages;

  static OcrRequest _setLanguages(OcrRequest root, List<String> value) =>
      root.copyWith(languages: value);

  ZorphyLens<OcrRequest, bool> get fast => const ZorphyLens<OcrRequest, bool>(
    path: OcrRequest.fastPointer,
    get: _getFast,
    set: _setFast,
  );

  static bool _getFast(OcrRequest root) => root.fast;

  static OcrRequest _setFast(OcrRequest root, bool value) =>
      root.copyWith(fast: value);
}

/// Typed field descriptors over [OcrRequest] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `OcrRequestFields.all`.
abstract final class OcrRequestFields {
  static const ZorphyField<OcrRequest, List<int>> imageBytes =
      ZorphyField<OcrRequest, List<int>>(
        name: 'imageBytes',
        jsonKey: 'imageBytes',
        pointer: OcrRequest.imageBytesPointer,
        get: _getImageBytes,
        set: _setImageBytes,
      );

  static const ZorphyField<OcrRequest, List<String>> languages =
      ZorphyField<OcrRequest, List<String>>(
        name: 'languages',
        jsonKey: 'languages',
        pointer: OcrRequest.languagesPointer,
        get: _getLanguages,
        set: _setLanguages,
      );

  static const ZorphyField<OcrRequest, bool> fast =
      ZorphyField<OcrRequest, bool>(
        name: 'fast',
        jsonKey: 'fast',
        pointer: OcrRequest.fastPointer,
        get: _getFast,
        set: _setFast,
      );

  static final List<ZorphyField<OcrRequest, Object?>> all = List.unmodifiable([
    imageBytes.asObject,
    languages.asObject,
    fast.asObject,
  ]);

  static List<int> _getImageBytes(OcrRequest root) => root.imageBytes;

  static OcrRequest _setImageBytes(OcrRequest root, List<int> value) =>
      root.copyWith(imageBytes: value);

  static List<String> _getLanguages(OcrRequest root) => root.languages;

  static OcrRequest _setLanguages(OcrRequest root, List<String> value) =>
      root.copyWith(languages: value);

  static bool _getFast(OcrRequest root) => root.fast;

  static OcrRequest _setFast(OcrRequest root, bool value) =>
      root.copyWith(fast: value);
}

/// The reflection-free value descriptor for [OcrRequest] (arrrrny/zorphy#1167).
final class _OcrRequestDescriptor implements ZorphyValueDescriptor<OcrRequest> {
  const _OcrRequestDescriptor._();

  String get typeName {
    return 'OcrRequest';
  }

  List<Field<OcrRequest, Object?>> get fields {
    return [
      Field<OcrRequest, Object?>(
        'imageBytes',
        (entity) => entity.imageBytes,
        (entity, value) => entity.copyWith(imageBytes: value as List<int>),
      ),
      Field<OcrRequest, Object?>(
        'languages',
        (entity) => entity.languages,
        (entity, value) => entity.copyWith(languages: value as List<String>),
      ),
      Field<OcrRequest, Object?>(
        'fast',
        (entity) => entity.fast,
        (entity, value) => entity.copyWith(fast: value as bool),
      ),
    ];
  }

  Map<String, Object?> toWire(OcrRequest entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<OcrRequest> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return OcrRequest.fromWire(raw, mode: mode);
  }

  Field<OcrRequest, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }
}
