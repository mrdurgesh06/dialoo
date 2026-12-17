import 'package:dialoo/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ResolvedConfig resolve({String url = '', String env = '', bool release = false}) =>
      resolveConfig(apiBaseUrl: url, environment: env, release: release);

  test('debug and test runs never fall back to production', () {
    final r = resolve();
    expect(r.apiBaseUrl, AppConfig.localApiBaseUrl);
    expect(r.environment, 'local');
    expect(r.error, isNull);
    expect(r.apiBaseUrl, isNot(contains('onrender')));
    // The test run itself is configured the same way.
    expect(AppConfig.apiBaseUrl, isNot(contains('onrender')));
  });

  test('production is used only when asked for explicitly', () {
    expect(resolve(env: 'production', release: true).apiBaseUrl, AppConfig.productionApiBaseUrl);
    expect(resolve(env: 'production', release: true).error, isNull);
    expect(resolve(url: AppConfig.productionApiBaseUrl, release: true).environment, 'production');
    expect(resolve(env: 'production').apiBaseUrl, AppConfig.productionApiBaseUrl);
  });

  test('release builds reject missing, invalid or plain-HTTP configuration', () {
    expect(resolve(release: true).error, isNotNull);
    expect(resolve(url: 'http://192.168.1.5:8080/api/v1', release: true).error, isNotNull);
    expect(resolve(url: 'not a url', release: true).error, isNotNull);
    expect(resolve(env: 'prod', release: true).error, isNotNull);
    expect(resolve(url: 'https://staging.example.test/api/v1', env: 'staging', release: true).error, isNull);
  });

  test('explicit local URLs work in debug', () {
    final r = resolve(url: 'http://10.0.2.2:8080/api/v1');
    expect(r.error, isNull);
    expect(r.apiBaseUrl, 'http://10.0.2.2:8080/api/v1');
    expect(r.environment, 'custom');
    expect(resolve(env: 'staging').error, isNotNull);
  });
}
