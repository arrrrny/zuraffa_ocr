// dart format width=80
part of 'ocr_result.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class OcrResult implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const OcrResult({required this.text, required this.blocks, this.language});

  OcrResult.fromTrusted({
    required this.text,
    required List<OcrTextBlock> blocks,
    this.language,
  }) : blocks = List<OcrTextBlock>.unmodifiable(blocks);

  final String text;

  final List<OcrTextBlock> blocks;

  final String? language;

  static const OcrResultLenses lenses = OcrResultLenses();

  static const ZorphyValueDescriptor<OcrResult> descriptor =
      _OcrResultDescriptor._();

  static const String textPointer = '/text';

  static const String blocksPointer = '/blocks';

  static const String languagePointer = '/language';

  OcrResultCopyWith get copyWith => _OcrResultCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is OcrResult &&
        this.text == other.text &&
        ZorphyCollections.equals(this.blocks, other.blocks) &&
        this.language == other.language;
  }

  @override
  int get hashCode =>
      Object.hashAll([text, ZorphyCollections.hash(blocks), language]);

  @override
  String toString() =>
      'OcrResult(text: ${text}, blocks: ${blocks}, language: ${language})';

  static ZorphyBoundaryResult<OcrResult> fromWire(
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
      return BoundaryErr<OcrResult>(
        targetType: 'OcrResult',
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
        if (!<String>{'text', 'blocks', 'language'}.contains(key)) {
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
    final Object? raw_text = rawMap['text'];
    final String? _text = _boundaryAs<String>(
      raw_text,
      textPointer,
      violations,
    );
    final Object? raw_blocks = rawMap['blocks'];
    List<OcrTextBlock>? _blocks;
    final list_blocks = _boundaryList(raw_blocks, blocksPointer, violations);
    if (list_blocks != null) {
      final decoded_blocks = <OcrTextBlock>[];
      for (var i = 0; i < list_blocks.length; i++) {
        final path_blocks = blocksPointer + '[$i]';
        final element_blocks = _boundaryObject(
          list_blocks[i],
          path_blocks,
          violations,
        );
        if (element_blocks != null) {
          OcrTextBlock.fromWire(
            element_blocks,
            mode: mode,
            depth: depth + 1,
            maxDepth: maxDepth,
          ).fold(
            (value) => decoded_blocks.add(value),
            (error) => violations.addAll(
              _boundaryPrefix(error.violations, path_blocks),
            ),
          );
        }
      }
      _blocks = decoded_blocks;
    }
    final Object? raw_language = rawMap['language'];
    String? _language;
    if (raw_language != null) {
      _language = _boundaryAs<String>(
        raw_language,
        languagePointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<OcrResult>(
        targetType: 'OcrResult',
        violations: violations,
      );
    }
    return BoundaryOk<OcrResult>(
      OcrResult.fromTrusted(
        text: _text!,
        blocks: _blocks!,
        language: _language,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding OcrResult',
      );
    }
    final map = <String, Object?>{};
    map['text'] = this.text;
    map['blocks'] = this.blocks
        .map((e) => e.toWire(depth: depth + 1, maxDepth: maxDepth))
        .toList();
    final _language = this.language;
    if (_language != null) {
      map['language'] = _language;
    }
    return map;
  }

  static ZorphyBoundaryResult<OcrResult> fromJson(Map<String, dynamic> json) {
    return OcrResult.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [OcrResult].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<OcrResult, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      textPointer => ZorphyLens<OcrResult, Object?>(
        path: textPointer,
        get: (root) => root.text,
        set: (root, value) => root.copyWith(text: value as String),
      ),
      blocksPointer => ZorphyLens<OcrResult, Object?>(
        path: blocksPointer,
        get: (root) => root.blocks,
        set: (root, value) =>
            root.copyWith(blocks: value as List<OcrTextBlock>),
      ),
      languagePointer => ZorphyLens<OcrResult, Object?>(
        path: languagePointer,
        get: (root) => root.language,
        set: (root, value) => root.copyWith(language: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class OcrResultCopyWith {
  OcrResult call({
    String? text,
    List<OcrTextBlock>? blocks,
    Object? language = _sentinel,
  });
}

final class _OcrResultCopyWith implements OcrResultCopyWith {
  const _OcrResultCopyWith(this._value);

  final OcrResult _value;

  @override
  OcrResult call({Object? text, Object? blocks, Object? language = _sentinel}) {
    _value;
    return OcrResult.fromTrusted(
      text: text == null ? _value.text : text as String,
      blocks: blocks == null ? _value.blocks : blocks as List<OcrTextBlock>,
      language: _zorphyCopyWithIdentical(language, _sentinel)
          ? _value.language
          : language as String?,
    );
  }
}

class OcrResultMockData {
  OcrResultMockData._();

  static OcrResult single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'OcrResultMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return OcrResult.fromTrusted(
      text: 'text-${seed}',
      blocks: [?OcrTextBlockMockData.maybeSingle(seed: seed, depth: depth + 1)],
      language: 'language-${seed}',
    );
  }

  static OcrResult? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<OcrResult> list({int count = 10}) {
    return List<OcrResult>.generate(count, (index) => single(seed: index));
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

List<FieldViolation> _boundaryPrefix(
  List<FieldViolation> violations,
  String path,
) {
  return violations
      .map(
        (violation) => FieldViolation(
          path: path + violation.path,
          expected: violation.expected,
          actual: violation.actual,
          code: violation.code,
        ),
      )
      .toList();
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

Map<String, Object?>? _boundaryObject(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is Map<String, Object?>) {
    return value;
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'Map<String, Object?>',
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

/// Typed lenses over [OcrResult] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `OcrResult.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class OcrResultLenses {
  const OcrResultLenses();

  ZorphyLens<OcrResult, String> get text => const ZorphyLens<OcrResult, String>(
    path: OcrResult.textPointer,
    get: _getText,
    set: _setText,
  );

  static String _getText(OcrResult root) => root.text;

  static OcrResult _setText(OcrResult root, String value) =>
      root.copyWith(text: value);

  ZorphyLens<OcrResult, List<OcrTextBlock>> get blocks =>
      const ZorphyLens<OcrResult, List<OcrTextBlock>>(
        path: OcrResult.blocksPointer,
        get: _getBlocks,
        set: _setBlocks,
      );

  static List<OcrTextBlock> _getBlocks(OcrResult root) => root.blocks;

  static OcrResult _setBlocks(OcrResult root, List<OcrTextBlock> value) =>
      root.copyWith(blocks: value);

  ZorphyLens<OcrResult, String?> get language =>
      const ZorphyLens<OcrResult, String?>(
        path: OcrResult.languagePointer,
        get: _getLanguage,
        set: _setLanguage,
      );

  static String? _getLanguage(OcrResult root) => root.language;

  static OcrResult _setLanguage(OcrResult root, String? value) =>
      root.copyWith(language: value);
}

/// Typed field descriptors over [OcrResult] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `OcrResultFields.all`.
abstract final class OcrResultFields {
  static const ZorphyField<OcrResult, String> text =
      ZorphyField<OcrResult, String>(
        name: 'text',
        jsonKey: 'text',
        pointer: OcrResult.textPointer,
        get: _getText,
        set: _setText,
      );

  static const ZorphyField<OcrResult, List<OcrTextBlock>> blocks =
      ZorphyField<OcrResult, List<OcrTextBlock>>(
        name: 'blocks',
        jsonKey: 'blocks',
        pointer: OcrResult.blocksPointer,
        get: _getBlocks,
        set: _setBlocks,
      );

  static const ZorphyField<OcrResult, String?> language =
      ZorphyField<OcrResult, String?>(
        name: 'language',
        jsonKey: 'language',
        pointer: OcrResult.languagePointer,
        get: _getLanguage,
        set: _setLanguage,
      );

  static final List<ZorphyField<OcrResult, Object?>> all = List.unmodifiable([
    text.asObject,
    blocks.asObject,
    language.asObject,
  ]);

  static String _getText(OcrResult root) => root.text;

  static OcrResult _setText(OcrResult root, String value) =>
      root.copyWith(text: value);

  static List<OcrTextBlock> _getBlocks(OcrResult root) => root.blocks;

  static OcrResult _setBlocks(OcrResult root, List<OcrTextBlock> value) =>
      root.copyWith(blocks: value);

  static String? _getLanguage(OcrResult root) => root.language;

  static OcrResult _setLanguage(OcrResult root, String? value) =>
      root.copyWith(language: value);
}

/// The reflection-free value descriptor for [OcrResult] (arrrrny/zorphy#1167).
final class _OcrResultDescriptor implements ZorphyValueDescriptor<OcrResult> {
  const _OcrResultDescriptor._();

  String get typeName {
    return 'OcrResult';
  }

  List<Field<OcrResult, Object?>> get fields {
    return [
      Field<OcrResult, Object?>(
        'text',
        (entity) => entity.text,
        (entity, value) => entity.copyWith(text: value as String),
      ),
      Field<OcrResult, Object?>(
        'blocks',
        (entity) => entity.blocks,
        (entity, value) => entity.copyWith(blocks: value as List<OcrTextBlock>),
      ),
      Field<OcrResult, Object?>(
        'language',
        (entity) => entity.language,
        (entity, value) => entity.copyWith(language: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(OcrResult entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<OcrResult> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return OcrResult.fromWire(raw, mode: mode);
  }

  Field<OcrResult, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }
}
