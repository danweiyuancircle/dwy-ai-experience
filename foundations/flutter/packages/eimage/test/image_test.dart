import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dwy_image/dwy_image.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

PageRoute<T> _route<T>(RouteSettings settings, WidgetBuilder builder) =>
    PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    );

void main() {
  testWidgets('network tracking follows live decodes and reused providers', (
    tester,
  ) async {
    final owner = (await tester.runAsync(() => TestCache.create('eviction')))!;
    addTearDown(() => tester.runAsync(owner.close));
    final cache = owner.cache;
    final uri = Uri.parse('https://images.example.test/avatar.png');
    final source = EImageSource.network(uri, cache: cache);
    final small = source.provider(cacheWidth: 32);
    final original = source.provider();
    expect(cache.trackedUrlCount, 0);
    await tester.runAsync(() async {
      await cache.manager.putFile(
        uri.toString(),
        await imageBytes(),
        key: cache.keyFor(uri),
        fileExtension: 'png',
      );
    });
    Future<void> load(ImageProvider<Object> image) async {
      await tester.runAsync(() async {
        final done = Completer<void>();
        final stream = image.resolve(ImageConfiguration.empty);
        final listener = ImageStreamListener((frame, _) {
          frame.dispose();
          done.complete();
        }, onError: done.completeError);
        stream.addListener(listener);
        await done.future.whenComplete(() => stream.removeListener(listener));
      });
      await tester.pump();
    }

    await load(original);
    await load(small);
    expect(cache.trackedUrlCount, 1);
    expect(await original.evict(), isTrue);
    // Flutter releases cache handles after the next rendered frame.
    tester.binding.scheduleFrame();
    await tester.pump();
    expect(cache.trackedUrlCount, 1);
    expect(await small.evict(), isTrue);
    tester.binding.scheduleFrame();
    await tester.pump();
    expect(cache.trackedUrlCount, 0);
    await load(small);
    await tester.runAsync(source.invalidate);
    expect(
      (await small.obtainCacheStatus(configuration: ImageConfiguration.empty))!
          .untracked,
      isTrue,
    );
    expect(cache.trackedUrlCount, 0);
  });

  testWidgets('memory images decode to bounds while preserving aspect ratio', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    final bytes = await tester.runAsync(imageBytes);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff007aff),
        pageRouteBuilder: _route,
        home: Center(
          child: EImage(
            source: EImageSource.memory(bytes!),
            width: 100,
            height: 100,
            semanticLabel: 'Sample picture',
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    final image = tester.widget<RawImage>(find.byType(RawImage)).image!;
    expect(image.width / image.height, 2);
    expect(image.width, lessThanOrEqualTo(100));
    expect(tester.getSize(find.byType(EImage)), const Size(100, 100));
    expect(find.bySemanticsLabel('Sample picture'), findsOneWidget);
  });

  testWidgets(
    'failed image keeps layout and retry remains usable with large text',
    (tester) async {
      final source = EImageSource.memory(Uint8List.fromList([0, 1, 2]));
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff007aff),
          pageRouteBuilder: _route,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Center(
            child: EImage(
              source: source,
              width: 80,
              height: 80,
              retryLabel: 'Retry image',
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(EImage)), const Size(80, 80));
      expect(find.text('Retry image'), findsOneWidget);
      await tester.tap(find.text('Retry image'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Retry image'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'network prefetch caches, invalidation reloads and scope clear is isolated',
    (tester) async {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff007aff),
          pageRouteBuilder: _route,
          home: const SizedBox(),
        ),
      );
      final context = tester.element(find.byType(SizedBox));
      await tester.runAsync(
        () => HttpOverrides.runWithHttpOverrides(() async {
          final bytes = await imageBytes();
          var requests = 0;
          final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
          final serving = server.forEach((request) async {
            requests++;
            expect(request.headers.value('x-image-test'), 'present');
            if (requests <= 2) {
              request.response.statusCode = 503;
              await request.response.close();
              return;
            }
            request.response.headers.contentType = ContentType('image', 'png');
            request.response.headers.set('cache-control', 'max-age=3600');
            request.response.add(bytes);
            await request.response.close();
          });
          final first = await TestCache.create('widget_account_a');
          final second = await TestCache.create('widget_account_b');
          try {
            final uri = Uri.parse('http://127.0.0.1:${server.port}/photo.png');
            final a = EImageSource.network(
              uri,
              cache: first.cache,
              headers: const {'x-image-test': 'present'},
            );
            final b = EImageSource.network(
              uri,
              cache: second.cache,
              headers: const {'x-image-test': 'present'},
            );
            for (final width in [null, 40]) {
              await expectLater(
                a.prefetch(context, cacheWidth: width),
                throwsA(isA<HttpExceptionWithStatus>()),
              );
              await Future<void>.delayed(Duration.zero);
              final status = await a
                  .provider(cacheWidth: width)
                  .obtainCacheStatus(configuration: ImageConfiguration.empty);
              expect(status!.untracked, isTrue);
            }
            await a.prefetch(context);
            await a.prefetch(context, cacheWidth: 40);
            await a.prefetch(context, cacheWidth: 40);
            expect(requests, 3);
            final key = first.cache.keyFor(uri);
            expect(await first.cache.manager.getFileFromCache(key), isNotNull);
            await a.invalidate();
            await a.prefetch(context, cacheWidth: 40);
            expect(requests, 4);
            await b.prefetch(context, cacheWidth: 40);
            expect(requests, 5);
            await first.cache.clear();
            expect(await first.cache.manager.getFileFromCache(key), isNull);
            expect(
              await second.cache.manager.getFileFromCache(
                second.cache.keyFor(uri),
              ),
              isNotNull,
            );
            await b.prefetch(context, cacheWidth: 40);
            expect(requests, 5);
          } finally {
            await first.close();
            await second.close();
            await server.close(force: true);
            await serving;
          }
        }, RealHttpOverrides()),
      );
      await tester.pump();
    },
  );
}
