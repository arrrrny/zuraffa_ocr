// dart format width=80
part of 'ocr_text_block.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class OcrTextBlock
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const OcrTextBlock({
    required this.text,
    required this.confidence,
    this.left = 0,
    this.top = 0,
    this.width = 0,
    this.height = 0,
    this.language,
  });

  const OcrTextBlock.fromTrusted({
    required this.text,
    required this.confidence,
    this.left = 0,
    this.top = 0,
    this.width = 0,
    this.height = 0,
    this.language,
  });

  final String text;

  final double confidence;

  final int left;

  final int top;

  final int width;

  final int height;

  final String? language;

  static const OcrTextBlockLenses lenses = OcrTextBlockLenses();

  static const ZorphyValueDescriptor<OcrTextBlock> descriptor =
      _OcrTextBlockDescriptor._();

  static const String textPointer = '/text';

  static const String confidencePointer = '/confidence';

  static const String leftPointer = '/left';

  static const String topPointer = '/top';

  static const String widthPointer = '/width';

  static const String heightPointer = '/height';

  static const String languagePointer = '/language';

  OcrTextBlockCopyWith get copyWith => _OcrTextBlockCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is OcrTextBlock &&
        this.text == other.text &&
        this.confidence == other.confidence &&
        this.left == other.left &&
        this.top == other.top &&
        this.width == other.width &&
        this.height == other.height &&
        this.language == other.language;
  }

  @override
  int get hashCode =>
      Object.hashAll([text, confidence, left, top, width, height, language]);

  @override
  String toString() =>
      'OcrTextBlock(text: ${text}, confidence: ${confidence}, left: ${left}, top: ${top}, width: ${width}, height: ${height}, language: ${language})';

  static ZorphyBoundaryResult<OcrTextBlock> fromWire(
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
      return BoundaryErr<OcrTextBlock>(
        targetType: 'OcrTextBlock',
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
        if (!<String>{
          'text',
          'confidence',
          'left',
          'top',
          'width',
          'height',
          'language',
        }.contains(key)) {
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
    final Object? raw_confidence = rawMap['confidence'];
    final double? _confidence = _boundaryDouble(
      raw_confidence,
      confidencePointer,
      violations,
    );
    final Object? raw_left = rawMap['left'];
    int? _left;
    if (rawMap.containsKey('left')) {
      _left = _boundaryAs<int>(raw_left, leftPointer, violations);
    }
    final Object? raw_top = rawMap['top'];
    int? _top;
    if (rawMap.containsKey('top')) {
      _top = _boundaryAs<int>(raw_top, topPointer, violations);
    }
    final Object? raw_width = rawMap['width'];
    int? _width;
    if (rawMap.containsKey('width')) {
      _width = _boundaryAs<int>(raw_width, widthPointer, violations);
    }
    final Object? raw_height = rawMap['height'];
    int? _height;
    if (rawMap.containsKey('height')) {
      _height = _boundaryAs<int>(raw_height, heightPointer, violations);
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
      return BoundaryErr<OcrTextBlock>(
        targetType: 'OcrTextBlock',
        violations: violations,
      );
    }
    return BoundaryOk<OcrTextBlock>(
      OcrTextBlock.fromTrusted(
        text: _text!,
        confidence: _confidence!,
        left: rawMap.containsKey('left') ? _left! : _zorphyDefault_left(),
        top: rawMap.containsKey('top') ? _top! : _zorphyDefault_top(),
        width: rawMap.containsKey('width') ? _width! : _zorphyDefault_width(),
        height: rawMap.containsKey('height')
            ? _height!
            : _zorphyDefault_height(),
        language: _language,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding OcrTextBlock',
      );
    }
    final map = <String, Object?>{};
    map['text'] = this.text;
    map['confidence'] = this.confidence;
    map['left'] = this.left;
    map['top'] = this.top;
    map['width'] = this.width;
    map['height'] = this.height;
    final _language = this.language;
    if (_language != null) {
      map['language'] = _language;
    }
    return map;
  }

  static int _zorphyDefault_left() {
    return 0;
  }

  static int _zorphyDefault_top() {
    return 0;
  }

  static int _zorphyDefault_width() {
    return 0;
  }

  static int _zorphyDefault_height() {
    return 0;
  }

  static ZorphyBoundaryResult<OcrTextBlock> fromJson(
    Map<String, dynamic> json,
  ) {
    return OcrTextBlock.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [OcrTextBlock].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<OcrTextBlock, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      textPointer => ZorphyLens<OcrTextBlock, Object?>(
        path: textPointer,
        get: (root) => root.text,
        set: (root, value) => root.copyWith(text: value as String),
      ),
      confidencePointer => ZorphyLens<OcrTextBlock, Object?>(
        path: confidencePointer,
        get: (root) => root.confidence,
        set: (root, value) => root.copyWith(confidence: value as double),
      ),
      leftPointer => ZorphyLens<OcrTextBlock, Object?>(
        path: leftPointer,
        get: (root) => root.left,
        set: (root, value) => root.copyWith(left: value as int),
      ),
      topPointer => ZorphyLens<OcrTextBlock, Object?>(
        path: topPointer,
        get: (root) => root.top,
        set: (root, value) => root.copyWith(top: value as int),
      ),
      widthPointer => ZorphyLens<OcrTextBlock, Object?>(
        path: widthPointer,
        get: (root) => root.width,
        set: (root, value) => root.copyWith(width: value as int),
      ),
      heightPointer => ZorphyLens<OcrTextBlock, Object?>(
        path: heightPointer,
        get: (root) => root.height,
        set: (root, value) => root.copyWith(height: value as int),
      ),
      languagePointer => ZorphyLens<OcrTextBlock, Object?>(
        path: languagePointer,
        get: (root) => root.language,
        set: (root, value) => root.copyWith(language: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class OcrTextBlockCopyWith {
  OcrTextBlock call({
    String? text,
    double? confidence,
    int? left,
    int? top,
    int? width,
    int? height,
    Object? language = _sentinel,
  });
}

final class _OcrTextBlockCopyWith implements OcrTextBlockCopyWith {
  const _OcrTextBlockCopyWith(this._value);

  final OcrTextBlock _value;

  @override
  OcrTextBlock call({
    Object? text,
    Object? confidence,
    Object? left,
    Object? top,
    Object? width,
    Object? height,
    Object? language = _sentinel,
  }) {
    _value;
    return OcrTextBlock.fromTrusted(
      text: text == null ? _value.text : text as String,
      confidence: confidence == null ? _value.confidence : confidence as double,
      left: left == null ? _value.left : left as int,
      top: top == null ? _value.top : top as int,
      width: width == null ? _value.width : width as int,
      height: height == null ? _value.height : height as int,
      language: _zorphyCopyWithIdentical(language, _sentinel)
          ? _value.language
          : language as String?,
    );
  }
}

class OcrTextBlockMockData {
  OcrTextBlockMockData._();

  static OcrTextBlock single({int seed = 0, int depth = 0}) {
    return OcrTextBlock.fromTrusted(
      text: 'text-${seed}',
      confidence: (seed % 97 + 778).toDouble() + 0.5,
      left: seed % 97 + 767,
      top: seed % 97 + 29,
      width: seed % 97 + 854,
      height: seed % 97 + 703,
      language: 'language-${seed}',
    );
  }

  static OcrTextBlock? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<OcrTextBlock> list({int count = 10}) {
    return List<OcrTextBlock>.generate(count, (index) => single(seed: index));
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

double? _boundaryDouble(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is double) {
    return value;
  }
  if (value is num) {
    return value.toDouble();
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'double',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

/// Typed lenses over [OcrTextBlock] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `OcrTextBlock.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class OcrTextBlockLenses {
  const OcrTextBlockLenses();

  ZorphyLens<OcrTextBlock, String> get text =>
      const ZorphyLens<OcrTextBlock, String>(
        path: OcrTextBlock.textPointer,
        get: _getText,
        set: _setText,
      );

  static String _getText(OcrTextBlock root) => root.text;

  static OcrTextBlock _setText(OcrTextBlock root, String value) =>
      root.copyWith(text: value);

  ZorphyLens<OcrTextBlock, double> get confidence =>
      const ZorphyLens<OcrTextBlock, double>(
        path: OcrTextBlock.confidencePointer,
        get: _getConfidence,
        set: _setConfidence,
      );

  static double _getConfidence(OcrTextBlock root) => root.confidence;

  static OcrTextBlock _setConfidence(OcrTextBlock root, double value) =>
      root.copyWith(confidence: value);

  ZorphyLens<OcrTextBlock, int> get left => const ZorphyLens<OcrTextBlock, int>(
    path: OcrTextBlock.leftPointer,
    get: _getLeft,
    set: _setLeft,
  );

  static int _getLeft(OcrTextBlock root) => root.left;

  static OcrTextBlock _setLeft(OcrTextBlock root, int value) =>
      root.copyWith(left: value);

  ZorphyLens<OcrTextBlock, int> get top => const ZorphyLens<OcrTextBlock, int>(
    path: OcrTextBlock.topPointer,
    get: _getTop,
    set: _setTop,
  );

  static int _getTop(OcrTextBlock root) => root.top;

  static OcrTextBlock _setTop(OcrTextBlock root, int value) =>
      root.copyWith(top: value);

  ZorphyLens<OcrTextBlock, int> get width =>
      const ZorphyLens<OcrTextBlock, int>(
        path: OcrTextBlock.widthPointer,
        get: _getWidth,
        set: _setWidth,
      );

  static int _getWidth(OcrTextBlock root) => root.width;

  static OcrTextBlock _setWidth(OcrTextBlock root, int value) =>
      root.copyWith(width: value);

  ZorphyLens<OcrTextBlock, int> get height =>
      const ZorphyLens<OcrTextBlock, int>(
        path: OcrTextBlock.heightPointer,
        get: _getHeight,
        set: _setHeight,
      );

  static int _getHeight(OcrTextBlock root) => root.height;

  static OcrTextBlock _setHeight(OcrTextBlock root, int value) =>
      root.copyWith(height: value);

  ZorphyLens<OcrTextBlock, String?> get language =>
      const ZorphyLens<OcrTextBlock, String?>(
        path: OcrTextBlock.languagePointer,
        get: _getLanguage,
        set: _setLanguage,
      );

  static String? _getLanguage(OcrTextBlock root) => root.language;

  static OcrTextBlock _setLanguage(OcrTextBlock root, String? value) =>
      root.copyWith(language: value);
}

/// Typed field descriptors over [OcrTextBlock] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `OcrTextBlockFields.all`.
abstract final class OcrTextBlockFields {
  static const ZorphyField<OcrTextBlock, String> text =
      ZorphyField<OcrTextBlock, String>(
        name: 'text',
        jsonKey: 'text',
        pointer: OcrTextBlock.textPointer,
        get: _getText,
        set: _setText,
      );

  static const ZorphyField<OcrTextBlock, double> confidence =
      ZorphyField<OcrTextBlock, double>(
        name: 'confidence',
        jsonKey: 'confidence',
        pointer: OcrTextBlock.confidencePointer,
        get: _getConfidence,
        set: _setConfidence,
      );

  static const ZorphyField<OcrTextBlock, int> left =
      ZorphyField<OcrTextBlock, int>(
        name: 'left',
        jsonKey: 'left',
        pointer: OcrTextBlock.leftPointer,
        get: _getLeft,
        set: _setLeft,
      );

  static const ZorphyField<OcrTextBlock, int> top =
      ZorphyField<OcrTextBlock, int>(
        name: 'top',
        jsonKey: 'top',
        pointer: OcrTextBlock.topPointer,
        get: _getTop,
        set: _setTop,
      );

  static const ZorphyField<OcrTextBlock, int> width =
      ZorphyField<OcrTextBlock, int>(
        name: 'width',
        jsonKey: 'width',
        pointer: OcrTextBlock.widthPointer,
        get: _getWidth,
        set: _setWidth,
      );

  static const ZorphyField<OcrTextBlock, int> height =
      ZorphyField<OcrTextBlock, int>(
        name: 'height',
        jsonKey: 'height',
        pointer: OcrTextBlock.heightPointer,
        get: _getHeight,
        set: _setHeight,
      );

  static const ZorphyField<OcrTextBlock, String?> language =
      ZorphyField<OcrTextBlock, String?>(
        name: 'language',
        jsonKey: 'language',
        pointer: OcrTextBlock.languagePointer,
        get: _getLanguage,
        set: _setLanguage,
      );

  static final List<ZorphyField<OcrTextBlock, Object?>> all = List.unmodifiable(
    [
      text.asObject,
      confidence.asObject,
      left.asObject,
      top.asObject,
      width.asObject,
      height.asObject,
      language.asObject,
    ],
  );

  static String _getText(OcrTextBlock root) => root.text;

  static OcrTextBlock _setText(OcrTextBlock root, String value) =>
      root.copyWith(text: value);

  static double _getConfidence(OcrTextBlock root) => root.confidence;

  static OcrTextBlock _setConfidence(OcrTextBlock root, double value) =>
      root.copyWith(confidence: value);

  static int _getLeft(OcrTextBlock root) => root.left;

  static OcrTextBlock _setLeft(OcrTextBlock root, int value) =>
      root.copyWith(left: value);

  static int _getTop(OcrTextBlock root) => root.top;

  static OcrTextBlock _setTop(OcrTextBlock root, int value) =>
      root.copyWith(top: value);

  static int _getWidth(OcrTextBlock root) => root.width;

  static OcrTextBlock _setWidth(OcrTextBlock root, int value) =>
      root.copyWith(width: value);

  static int _getHeight(OcrTextBlock root) => root.height;

  static OcrTextBlock _setHeight(OcrTextBlock root, int value) =>
      root.copyWith(height: value);

  static String? _getLanguage(OcrTextBlock root) => root.language;

  static OcrTextBlock _setLanguage(OcrTextBlock root, String? value) =>
      root.copyWith(language: value);
}

/// The reflection-free value descriptor for [OcrTextBlock] (arrrrny/zorphy#1167).
final class _OcrTextBlockDescriptor
    implements ZorphyValueDescriptor<OcrTextBlock> {
  const _OcrTextBlockDescriptor._();

  String get typeName {
    return 'OcrTextBlock';
  }

  List<Field<OcrTextBlock, Object?>> get fields {
    return [
      Field<OcrTextBlock, Object?>(
        'text',
        (entity) => entity.text,
        (entity, value) => entity.copyWith(text: value as String),
      ),
      Field<OcrTextBlock, Object?>(
        'confidence',
        (entity) => entity.confidence,
        (entity, value) => entity.copyWith(confidence: value as double),
      ),
      Field<OcrTextBlock, Object?>(
        'left',
        (entity) => entity.left,
        (entity, value) => entity.copyWith(left: value as int),
      ),
      Field<OcrTextBlock, Object?>(
        'top',
        (entity) => entity.top,
        (entity, value) => entity.copyWith(top: value as int),
      ),
      Field<OcrTextBlock, Object?>(
        'width',
        (entity) => entity.width,
        (entity, value) => entity.copyWith(width: value as int),
      ),
      Field<OcrTextBlock, Object?>(
        'height',
        (entity) => entity.height,
        (entity, value) => entity.copyWith(height: value as int),
      ),
      Field<OcrTextBlock, Object?>(
        'language',
        (entity) => entity.language,
        (entity, value) => entity.copyWith(language: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(OcrTextBlock entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<OcrTextBlock> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return OcrTextBlock.fromWire(raw, mode: mode);
  }

  Field<OcrTextBlock, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }
}
