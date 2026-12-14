import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ai_qari_project/app/app_theme.dart';
import 'package:ai_qari_project/features/auth/view_models/auth_view_models.dart';
import 'package:ai_qari_project/features/family/models/child_profile.dart';
import 'package:ai_qari_project/features/family/models/family_settings.dart';
import 'package:ai_qari_project/features/family/screens/family_settings_screen.dart';
import 'package:ai_qari_project/features/family/services/family_service.dart';
import 'package:ai_qari_project/features/family/view_models/family_view_models.dart';
import 'package:ai_qari_project/shared/index.dart';
import '../tool/courtyard_preview.dart' as preview;
import 'helpers/ambient_mascot_motion.dart';

class _NativeHttp extends HttpOverrides {}

class _ParentFixture extends FamilyService {
  _ParentFixture() : super(client: preview.previewClient);
  String savedName = 'Faisal';
  bool fail = false;
  int writes = 0;
  Completer<void>? barrier;
  @override
  String get parentName => savedName;
  @override
  Future<FamilySettings> fetchOrCreateSettings() async =>
      preview.previewFamily.settings;
  @override
  Future<List<ChildProfile>> fetchChildren() async =>
      preview.previewFamily.children;
  @override
  fetchLearningSummaries(List<ChildProfile> children) async =>
      preview.previewFamily.learningSummaries;
  @override
  Future<String> updateParentName(String name) async {
    writes++;
    await barrier?.future;
    if (fail) throw StateError('Offline');
    return savedName = name.trim();
  }
}

Widget _app(_ParentFixture fixture, {Widget? home}) => ProviderScope(
  overrides: [
    familyServiceProvider.overrideWithValue(fixture),
    currentUserEmailProvider.overrideWithValue('parent@example.com'),
  ],
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    home: home ?? const FamilySettingsScreen(),
  ),
);

void main() {
  useReducedMotionForAmbientMascots();
  setUpAll(() async {
    await (FontLoader(
      'Roboto',
    )..addFont(rootBundle.load('fonts/Roboto-Regular.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  test(
    'parent name uses authenticated metadata and survives a fresh fetch',
    () => HttpOverrides.runWithHttpOverrides(() async {
      var user = <String, dynamic>{
        'id': 'parent-1',
        'aud': 'authenticated',
        'email': 'parent@example.com',
        'created_at': '2026-01-01T00:00:00Z',
        'app_metadata': <String, dynamic>{},
        'user_metadata': {'full_name': 'Faisal', 'terms_accepted': true},
      };
      final writes = <Map<String, dynamic>>[];
      final payload = base64Url
          .encode(
            utf8.encode(
              jsonEncode({
                'sub': 'parent-1',
                'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
              }),
            ),
          )
          .replaceAll('=', '');
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        request.response.headers.contentType = ContentType.json;
        final body = await request
            .cast<List<int>>()
            .transform(utf8.decoder)
            .join();
        if (request.uri.path == '/auth/v1/token') {
          request.response.write(
            jsonEncode({
              'access_token': 'eyJhbGciOiJIUzI1NiJ9.$payload.signature',
              'token_type': 'bearer',
              'expires_in': 3600,
              'refresh_token': 'test-refresh',
              'user': user,
            }),
          );
        } else {
          expect(request.uri.path, '/auth/v1/user');
          expect(request.headers.value('authorization'), startsWith('Bearer '));
          if (request.method == 'PUT') {
            final data = jsonDecode(body) as Map<String, dynamic>;
            writes.add(data);
            expect(data['data'], {'full_name': 'Ayesha Khan'});
            expect(data.containsKey('email'), false);
            expect(data.containsKey('password'), false);
            user = {
              ...user,
              'user_metadata': {
                ...user['user_metadata'] as Map<String, dynamic>,
                ...data['data'] as Map<String, dynamic>,
              },
            };
          }
          request.response.write(jsonEncode(user));
        }
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));
      final client = SupabaseClient(
        'http://127.0.0.1:${server.port}',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      addTearDown(client.dispose);
      await client.auth.signInWithPassword(
        email: 'parent@example.com',
        password: 'test-password',
      );
      final service = FamilyService(client: client);
      expect(await service.updateParentName('  Ayesha Khan  '), 'Ayesha Khan');
      expect(service.parentName, 'Ayesha Khan');
      final fetched = await client.auth.getUser();
      expect(fetched.user!.userMetadata!['full_name'], 'Ayesha Khan');
      expect(fetched.user!.userMetadata!['terms_accepted'], true);
      await expectLater(service.updateParentName(' '), throwsArgumentError);
      await expectLater(service.updateParentName('A'), throwsArgumentError);
      expect(writes, hasLength(1));
    }, _NativeHttp()),
  );

  testWidgets(
    'parent name validation, save failure and retry keep the shared profile consistent',
    (tester) async {
      final fixture = _ParentFixture();
      await tester.pumpWidget(_app(fixture));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Faisal'));
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsOneWidget);
      expect(find.text('parent@example.com'), findsOneWidget);
      expect(
        tester
            .widget<AppButton>(find.widgetWithText(AppButton, 'Save name'))
            .onPressed,
        isNull,
      );
      await tester.enterText(find.byType(TextFormField), 'A');
      await tester.pump();
      await tester.tap(find.text('Save name'));
      await tester.pumpAndSettle();
      expect(find.text('Name must be at least 2 characters.'), findsOneWidget);
      expect(fixture.writes, 0);
      fixture.fail = true;
      await tester.enterText(find.byType(TextFormField), '  Ayesha Khan  ');
      await tester.pump();
      await tester.tap(find.text('Save name'));
      await tester.pumpAndSettle();
      expect(
        find.text('Could not save your name. Please try again.'),
        findsOneWidget,
      );
      expect(fixture.savedName, 'Faisal');
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        '  Ayesha Khan  ',
      );
      fixture.fail = false;
      await tester.tap(find.text('Save name'));
      await tester.pumpAndSettle();
      expect(fixture.savedName, 'Ayesha Khan');
      expect(find.text('Name updated.'), findsOneWidget);
      expect(
        tester
            .widget<AppButton>(find.widgetWithText(AppButton, 'Save name'))
            .onPressed,
        isNull,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Ayesha Khan'), findsOneWidget);
      await tester.tap(find.text('Ayesha Khan'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        'Ayesha Khan',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('saving disables further edits, sign-out and duplicate saves', (
    tester,
  ) async {
    final fixture = _ParentFixture()..barrier = Completer<void>();
    await tester.pumpWidget(_app(fixture, home: const ParentAccountScreen()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Ayesha');
    await tester.pump();
    await tester.tap(find.text('Save name'));
    await tester.pump();
    expect(
      tester.widget<TextFormField>(find.byType(TextFormField)).enabled,
      false,
    );
    expect(
      tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
      isNull,
    );
    expect(
      tester
          .widget<AppButton>(
            find.byWidgetPredicate(
              (widget) => widget is AppButton && widget.label == 'Save name',
            ),
          )
          .onPressed,
      isNull,
    );
    fixture.barrier!.complete();
    await tester.pumpAndSettle();
    expect(fixture.writes, 1);
    expect(fixture.savedName, 'Ayesha');
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(390, 844),
    const Size(740, 360),
    const Size(1000, 800),
    const Size(320, 740),
  ]) {
    for (final profile in [false, true]) {
      testWidgets('${profile ? 'profile' : 'settings'} layout at $size', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        tester.platformDispatcher.textScaleFactorTestValue = size.width == 320
            ? 2
            : 1;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final previousDisableShadows = debugDisableShadows;
        debugDisableShadows = false;
        addTearDown(() => debugDisableShadows = previousDisableShadows);
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: _app(
              _ParentFixture(),
              home: profile ? const ParentAccountScreen() : null,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (profile) {
          expect(find.text('Save name').hitTestable(), findsOneWidget);
        }
        if (Platform.environment['QARI_CAPTURE_DESIGN'] == '1') {
          await tester.runAsync(() async {
            final image =
                await (key.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final dir = Directory('.impeccable/review/parent-profile')
              ..createSync(recursive: true);
            File(
              '${dir.path}/${profile ? 'profile' : 'settings'}-${size.width.toInt()}.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        debugDisableShadows = previousDisableShadows;
      });
    }
  }
}
