import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/di/app_providers.dart';
import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/auth/auth_feature.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';
import 'package:kimi_client/features/onboarding/onboarding_feature.dart';
import 'package:dio/dio.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/l10n/gen/app_localizations_en.dart';
import 'package:kimi_client/l10n/gen/app_localizations_zh.dart';
import 'package:kimi_client/l10n/l10n.dart';

void main() {
  mainAcceptLanguageTests();
  test('L10n locale resolution and fallback helpers', () {
    expect(L10n.resolveLocale(const Locale('zh', 'CN')), const Locale('zh'));
    expect(L10n.resolveLocale(const Locale('en', 'US')), const Locale('en'));
    expect(L10n.forCode('en').commonCancel, 'Cancel');
    expect(L10n.forCode('zh').commonCancel, '取消');
  });

  testWidgets(
    'L10n falls back to Chinese without delegates and respects locale',
    (tester) async {
      late String bareCancel;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              bareCancel = L10n.of(context).commonCancel;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(bareCancel, '取消');

      late String localizedCancel;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Builder(
            builder: (context) {
              localizedCancel = L10n.of(context).commonCancel;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(localizedCancel, 'Cancel');
    },
  );

  test('AppLocaleModeNotifier persists and restores selection', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final services = AppServices.create(
      db: db,
      secureCredentialStore: InMemorySecureCredentialStore(),
      authCredentialStore: InMemoryAuthCredentialStore(),
      onboardingPrefs: InMemoryOnboardingPrefsStore(),
      enableNetworkIO: false,
    );
    final container = ProviderContainer(
      overrides: [appServicesProvider.overrideWithValue(services)],
    );
    addTearDown(container.dispose);
    await container
        .read(appLocaleModeProvider.notifier)
        .setMode(AppLocaleMode.en);

    final second = ProviderContainer(
      overrides: [appServicesProvider.overrideWithValue(services)],
    );
    addTearDown(second.dispose);
    await second.read(appLocaleModeProvider.notifier).load();
    expect(second.read(appLocaleModeProvider), AppLocaleMode.en);
  });
}

class _CaptureHandler extends RequestInterceptorHandler {
  RequestOptions? captured;
  @override
  void next(RequestOptions options) {
    captured = options;
  }
}

void mainAcceptLanguageTests() {
  test(
    'AcceptLanguageInterceptor follows L10n.current and preserves override',
    () {
      const interceptor = AcceptLanguageInterceptor();
      L10n.current = AppLocalizationsZh();
      var h = _CaptureHandler();
      interceptor.onRequest(RequestOptions(path: '/x'), h);
      expect(h.captured!.headers['Accept-Language'], 'zh');

      L10n.current = AppLocalizationsEn();
      h = _CaptureHandler();
      interceptor.onRequest(RequestOptions(path: '/x'), h);
      expect(h.captured!.headers['Accept-Language'], 'en');
      L10n.current = AppLocalizationsZh();

      h = _CaptureHandler();
      final explicit = RequestOptions(
        path: '/x',
        headers: <String, dynamic>{'Accept-Language': 'en'},
      );
      interceptor.onRequest(explicit, h);
      expect(h.captured!.headers['Accept-Language'], 'en');
    },
  );
}
