import 'dart:async';
import 'dart:typed_data';

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter/widgets.dart';

import 'cache.dart';
import 'local_file_stub.dart'
    if (dart.library.io) 'local_file_io.dart'
    as local;

/// Immutable image location. Keep memory buffers unchanged while in use.
/// Network URLs must not contain credentials; private images need an account cache.
final class EImageSource {
  EImageSource._(this._original);

  factory EImageSource.asset(
    String name, {
    String? package,
    AssetBundle? bundle,
  }) {
    if (name.trim().isEmpty) throw ArgumentError.value(name, 'name');
    return EImageSource._(AssetImage(name, package: package, bundle: bundle));
  }

  /// Local paths are supported on mobile/desktop, not web. File lifetime is owned
  /// by the application and must extend through image decoding.
  factory EImageSource.file(String path) {
    if (path.trim().isEmpty) throw ArgumentError.value(path, 'path');
    return EImageSource._(local.localImage(path));
  }

  factory EImageSource.memory(Uint8List bytes) {
    if (bytes.isEmpty)
      throw ArgumentError.value(
        bytes.length,
        'bytes',
        'Image bytes cannot be empty.',
      );
    return EImageSource._(MemoryImage(bytes));
  }

  factory EImageSource.network(
    Uri uri, {
    required EImageCache cache,
    Map<String, String> headers = const {},
  }) {
    if (!uri.hasAuthority ||
        !['https', 'http'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment) {
      throw ArgumentError(
        'Use an absolute HTTP(S) image URL without user info or fragments.',
      );
    }
    final key = cache.keyFor(uri);
    return EImageSource._(
      _ScopedImage(uri, cache, key, Map.unmodifiable(headers)),
    );
  }

  final ImageProvider<Object> _original;
  final Set<ImageProvider<Object>> _localVariants = {};

  /// Physical-pixel decode bounds for avatars, backgrounds or image widgets.
  /// The package does not create resized disk copies; invalidation removes the
  /// original and every decode size registered through this source/cache.
  ImageProvider<Object> provider({int? cacheWidth, int? cacheHeight}) {
    if ((cacheWidth != null && cacheWidth < 1) ||
        (cacheHeight != null && cacheHeight < 1)) {
      throw ArgumentError(
        'Decode dimensions must be positive physical pixels.',
      );
    }
    if (_original case final _ScopedImage network) {
      network.cache.ensureOpen();
      if (cacheWidth == null && cacheHeight == null) return network;
      return _ScopedImage(
        network.uri,
        network.cache,
        network.key,
        network.headers,
        width: cacheWidth,
        height: cacheHeight,
      ).variant;
    }
    final image = _resize(_original, cacheWidth, cacheHeight);
    _localVariants.add(image);
    return image;
  }

  /// Preloads and decodes this source, returning failures to the caller.
  /// Releases its listener before completing, so account teardown need not wait
  /// for the post-frame listener release performed by Flutter's precacheImage.
  Future<void> prefetch(
    BuildContext context, {
    int? cacheWidth,
    int? cacheHeight,
  }) {
    final done = Completer<void>();
    final stream = provider(
      cacheWidth: cacheWidth,
      cacheHeight: cacheHeight,
    ).resolve(createLocalImageConfiguration(context));
    late ImageStreamListener listener;
    listener = ImageStreamListener(
      (image, synchronous) {
        stream.removeListener(listener);
        image.dispose();
        done.complete();
      },
      onError: (Object error, StackTrace? stack) {
        stream.removeListener(listener);
        done.completeError(error, stack);
      },
    );
    stream.addListener(listener);
    return done.future;
  }

  /// Invalidates this source; network variants are evicted within its scope.
  /// Local invalidation covers decode sizes registered through this source.
  Future<void> invalidate() async {
    if (_original case final _ScopedImage network) {
      await network.cache.invalidate(network.uri);
      return;
    }
    final providers = {..._localVariants, _original};
    _localVariants.clear();
    for (final provider in providers) {
      await provider.evict();
    }
  }

  @override
  bool operator ==(Object other) =>
      other is EImageSource && other._original == _original;

  @override
  int get hashCode => _original.hashCode;

  @override
  String toString() =>
      'EImageSource(${_original is _ScopedImage ? 'network' : 'local'})';
}

ImageProvider<Object> _resize(
  ImageProvider<Object> image,
  int? width,
  int? height,
) => width == null && height == null
    ? image
    : ResizeImage(
        image,
        width: width,
        height: height,
        policy: ResizeImagePolicy.fit,
      );

// The cache namespace, not the request headers, identifies the account.
final class _ScopedImage extends ImageProvider<_ScopedImage> {
  _ScopedImage(
    this.uri,
    this.cache,
    this.key,
    this.headers, {
    int? width,
    int? height,
  }) {
    variant = _resize(this, width, height);
  }

  late final ImageProvider<Object> variant;
  final Uri uri;
  final EImageCache cache;
  final String key;
  final Map<String, String> headers;

  @override
  Future<_ScopedImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _ScopedImage key,
    ImageDecoderCallback decode,
  ) {
    final stream = _ScopedStream(cache.track(this.key, variant), _load(decode));
    // ResizeImage evicts its own failed key. The original must also leave pending.
    if (identical(variant, this)) {
      stream.addEphemeralErrorListener((_, _) => imageCache.evict(key));
    }
    return stream;
  }

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    // Drain the stream so stale entries finish refreshing before cache teardown.
    final bytes = await cache.manager
        .getFileStream(uri.toString(), key: key, headers: headers)
        .where((response) => response is FileInfo)
        .asyncMap((response) => (response as FileInfo).file.readAsBytes())
        .last;
    return decode(await ui.ImmutableBuffer.fromUint8List(bytes));
  }

  @override
  bool operator ==(Object other) => other is _ScopedImage && key == other.key;

  @override
  int get hashCode => key.hashCode;
}

final class _ScopedStream extends MultiFrameImageStreamCompleter {
  _ScopedStream(this._release, Future<ui.Codec> codec)
    : super(codec: codec, scale: 1);

  final VoidCallback _release;

  @override
  void onDisposed() {
    _release();
    super.onDisposed();
  }
}
