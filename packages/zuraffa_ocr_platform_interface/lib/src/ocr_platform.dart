import 'dart:async';
import 'dart:typed_data';

import 'package:zuraffa_core/zuraffa_core.dart';

/// The injected transport seam: the consuming app (or native shell) supplies
/// the actual channel call.
typedef OcrChannelInvoke = FutureOr<Object?> Function(
  String method,
  Map<String, Object?> args,
);

/// The adapter's taxonomy hook: map a native code to the typed failure, or
/// return null to fall through to the envelope default.
typedef OcrNativeErrorMapper = AppFailure? Function(
  String code,
  String message,
);

/// One recognized text block crossing the platform boundary.
///
/// The rectangle is in image pixels, origin top-left, the coordinate space
/// Vision and ML Kit both report after normalization by the adapter.
final class OcrPlatformTextBlock {
  /// Creates a text block.
  const OcrPlatformTextBlock({
    required this.text,
    required this.confidence,
    this.left = 0,
    this.top = 0,
    this.width = 0,
    this.height = 0,
    this.language,
  });

  /// The recognized text of this block.
  final String text;

  /// Recognition confidence in `[0, 1]`.
  final double confidence;

  /// Left edge of the block, in image pixels.
  final int left;

  /// Top edge of the block, in image pixels.
  final int top;

  /// Width of the block, in image pixels.
  final int width;

  /// Height of the block, in image pixels.
  final int height;

  /// The language the engine attributed to this block, when it reports one.
  final String? language;
}

/// One recognition result crossing the platform boundary: the full text plus
/// the per-block detail the native engine reported.
final class OcrPlatformText {
  /// Creates a recognition result.
  const OcrPlatformText({
    required this.text,
    required this.blocks,
    this.language,
  });

  /// The full recognized text, in reading order.
  final String text;

  /// The recognized blocks.
  final List<OcrPlatformTextBlock> blocks;

  /// The dominant language the engine detected, when it reports one.
  final String? language;
}

/// The endorsed platform interface every OS implementation extends.
///
/// It is a [ZfaPlatformPort] first: an implementation owns native handles and
/// must release them through [dispose] (idempotent, never throwing). On top of
/// that lifecycle it exposes whether the OS engine can answer ([isAvailable]),
/// the registration hook that binds it into the registry ([register]), and the
/// one OCR operation ([recognize]).
///
/// Implementations `extends` this class, directly or through
/// [ChannelOcrPlatform]: the contract token is only reachable through the
/// [OcrPlatform] constructor, so [verifyToken] can prove an object came from
/// this interface instead of merely claiming its shape.
abstract class OcrPlatform implements ZfaPlatformPort {
  /// Creates the interface, stamping the implementation with the contract
  /// token.
  const OcrPlatform() : _token = _interfaceToken;

  /// The token only this library can hand out.
  static const Object _interfaceToken = Object();

  /// The contract token this implementation carries.
  final Object _token;

  /// Verifies that [platform] extends this interface.
  ///
  /// A registry calls it before accepting an implementation: an object that
  /// only `implements` the shape cannot produce the private token, so it is
  /// rejected instead of silently replacing the contract.
  static void verifyToken(OcrPlatform platform) {
    Object? token;
    try {
      token = platform._token;
    } on NoSuchMethodError {
      // A foreign class may `implements OcrPlatform`: private members are not
      // part of the interface across libraries, so the read is a dynamic
      // no-such-method instead of the token.
      token = null;
    }
    if (!identical(token, _interfaceToken)) {
      throw ArgumentError.value(
        platform,
        'platform',
        'is not an OcrPlatform: extend OcrPlatform instead of implementing it',
      );
    }
  }

  /// Whether this platform's OCR engine can run on the current host.
  bool get isAvailable;

  /// Binds this implementation into the platform registry.
  Future<void> register();

  /// Recognizes text in [imageBytes].
  ///
  /// [context] is honored at both ends of the call: a done context never
  /// reaches the platform, and a result arriving after cancellation is
  /// discarded in favour of the context's abort failure.
  Future<Result<OcrPlatformText, AppFailure>> recognize({
    required Uint8List imageBytes,
    required List<String> languages,
    required bool fast,
    required ZfaContext context,
  });
}

/// The [AppFailure.code] an unregistered platform answers with.
const String ocrPlatformMissingCode = 'platform_missing_plugin';

/// The platform implementation used when no OS adapter registered: every
/// operation surfaces the typed `platform_missing_plugin` failure instead of
/// a null dereference at resolve time.
final class UnavailableOcrPlatform extends OcrPlatform {
  /// Creates the unavailable placeholder.
  const UnavailableOcrPlatform();

  @override
  bool get isAvailable => false;

  @override
  Future<void> register() async {}

  static AppFailure get _failure => AppFailure.notFound(
    message:
        'No OcrPlatform was registered — call the OS adapter registerWith() '
        'before resolving recognition.',
    code: ocrPlatformMissingCode,
  );

  @override
  Future<Result<OcrPlatformText, AppFailure>> recognize({
    required Uint8List imageBytes,
    required List<String> languages,
    required bool fast,
    required ZfaContext context,
  }) async => Result.err(_failure);

  @override
  Future<void> dispose() async {}
}

/// The process-wide platform slot, resettable for tests.
final ZfaPlatformPortRegistry<OcrPlatform> ocrPlatformRegistry =
    ZfaPlatformPortRegistry<OcrPlatform>(UnavailableOcrPlatform.new);

/// The registered platform implementation (created lazily).
OcrPlatform get ocrPlatform => ocrPlatformRegistry.port;

/// Binds [platform] as the process-wide implementation.
///
/// The platform is proven against the interface's token first
/// ([OcrPlatform.verifyToken]), so a foreign object cannot take the slot.
void registerOcrPlatform(OcrPlatform platform) {
  OcrPlatform.verifyToken(platform);
  ocrPlatformRegistry.register(platform);
}

/// Disposes and forgets the registered implementation, so the next read
/// creates a fresh one.
Future<void> resetOcrPlatformForTesting() =>
    ocrPlatformRegistry.resetForTesting();

/// Detaches [platform] from the process-wide slot when it is registered.
///
/// The production counterpart of [resetOcrPlatformForTesting]: a port that is
/// being released must stop answering as [ocrPlatform] (the next resolve
/// would bind the dead instance), but its owner already disposes it exactly
/// once. This only clears the slot; it never disposes.
void releaseOcrPlatform(OcrPlatform platform) {
  if (identical(ocrPlatform, platform)) {
    ocrPlatformRegistry.register(const UnavailableOcrPlatform());
  }
}

/// Disposes the registered implementation and closes the registry.
Future<void> disposeOcrPlatform() => ocrPlatformRegistry.dispose();
