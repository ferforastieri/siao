import 'package:flutter_test/flutter_test.dart';
import 'package:siao/core/toast/toast_controller.dart';
import 'package:siao/core/update/update_checker.dart';

void main() {
  group('version comparison', () {
    test('accepts a newer semantic version', () {
      expect(isNewerVersion('0.3.0', '0.2.2'), isTrue);
      expect(isNewerVersion('v0.2.10', '0.2.2'), isTrue);
      expect(isNewerVersion('1.0.0+12', '0.9.9+4'), isTrue);
    });

    test('ignores equal or older versions', () {
      expect(isNewerVersion('0.2.2', '0.2.2+8'), isFalse);
      expect(isNewerVersion('0.2.1', '0.2.2'), isFalse);
      expect(isNewerVersion('v0.2.2', '0.2.2'), isFalse);
    });
  });

  group('release parsing', () {
    test('reads the tag and prefers the APK asset', () {
      final release = parseLatestRelease({
        'tag_name': 'v0.3.0',
        'html_url': 'https://github.com/ferforastieri/siao/releases/tag/v0.3.0',
        'assets': [
          {
            'name': 'app-release.apk',
            'browser_download_url':
                'https://github.com/ferforastieri/siao/releases/download/v0.3.0/app-release.apk',
          },
        ],
      });

      expect(release, isNotNull);
      expect(release!.version, '0.3.0');
      expect(release.downloadUrl, endsWith('app-release.apk'));
    });

    test('falls back to the release page without an APK asset', () {
      final release = parseLatestRelease({
        'tag_name': '0.4.0',
        'html_url': 'https://github.com/ferforastieri/siao/releases/tag/0.4.0',
      });

      expect(release!.downloadUrl, contains('/releases/tag/0.4.0'));
    });

    test('ignores release links outside the official repository', () {
      final release = parseLatestRelease({
        'tag_name': 'v0.9.0',
        'html_url': 'https://example.com/fake-release',
        'assets': [
          {
            'name': 'app-release.apk',
            'browser_download_url': 'https://example.com/app-release.apk',
          },
        ],
      });

      expect(release, isNotNull);
      expect(release!.apkUrl, isNull);
      expect(release.pageUrl, 'https://github.com/ferforastieri/siao/releases/latest');
      expect(release.downloadUrl, isNot(contains('example.com')));
    });

    test('rejects an APK URL outside github.com even with an apk name', () {
      final release = parseLatestRelease({
        'tag_name': 'v0.9.0',
        'html_url': 'https://github.com/ferforastieri/siao/releases/tag/v0.9.0',
        'assets': [
          {
            'name': 'app-release.apk',
            'browser_download_url':
                'https://github.com/attacker/repo/releases/download/v0.9.0/app-release.apk',
          },
        ],
      });

      expect(release!.apkUrl, isNull);
    });

    test('reads the version from the release title when the tag is latest', () {
      final release = parseLatestRelease({
        'tag_name': 'latest',
        'name': 'Sião 0.3.0',
        'html_url': 'https://github.com/ferforastieri/siao/releases/tag/latest',
      });

      expect(release!.version, '0.3.0');
    });

    test('reads the version from an APK asset when tag and title lack it', () {
      final release = parseLatestRelease({
        'tag_name': 'latest',
        'name': 'Sião — última versão',
        'assets': [
          {
            'name': 'siao-0.3.0.apk',
            'browser_download_url':
                'https://github.com/ferforastieri/siao/releases/download/latest/siao-0.3.0.apk',
          },
        ],
      });

      expect(release!.version, '0.3.0');
      expect(release.downloadUrl, endsWith('siao-0.3.0.apk'));
    });
  });

  test('shows one actionable toast when a newer release exists', () async {
    final toast = ToastController();
    final opened = <Uri>[];
    final checker = UpdateChecker(
      toast: toast,
      installedVersion: () async => '0.2.2',
      fetchRelease: () async => {
        'tag_name': 'v0.3.0',
        'html_url': 'https://github.com/ferforastieri/siao/releases/tag/v0.3.0',
        'assets': [
          {
            'name': 'app-release.apk',
            'browser_download_url':
                'https://github.com/ferforastieri/siao/releases/download/v0.3.0/app-release.apk',
          },
        ],
      },
      openLink: (uri) async {
        opened.add(uri);
        return true;
      },
    );

    await checker.check();

    expect(toast.current, isNotNull);
    expect(toast.current!.message, contains('0.3.0'));
    expect(toast.current!.actionLabel, 'Baixar');

    toast.current!.onAction!.call();
    await Future<void>.delayed(Duration.zero);

    expect(opened, hasLength(1));
    expect(opened.single.toString(), endsWith('app-release.apk'));
    toast.clear();
  });

  test('stays silent for the installed version', () async {
    final toast = ToastController();
    final checker = UpdateChecker(
      toast: toast,
      installedVersion: () async => '0.2.2',
      fetchRelease: () async => {'tag_name': '0.2.2'},
      openLink: (_) async => true,
    );

    await checker.check();

    expect(toast.current, isNull);
  });

  test('does not repeat the same version in one session', () async {
    final toast = ToastController();
    final checker = UpdateChecker(
      toast: toast,
      installedVersion: () async => '0.2.2',
      fetchRelease: () async => {'tag_name': '0.3.0'},
      openLink: (_) async => true,
    );

    await checker.check();
    expect(toast.current, isNotNull);
    toast.clear();

    await checker.check();
    expect(toast.current, isNull);
  });

  test('fails silently when the network lookup throws', () async {
    final toast = ToastController();
    final checker = UpdateChecker(
      toast: toast,
      installedVersion: () async => '0.2.2',
      fetchRelease: () async => throw Exception('offline'),
      openLink: (_) async => true,
    );

    await checker.check();

    expect(toast.current, isNull);
  });

  test('exposes update state for the profile screen and downloads it',
      () async {
    final toast = ToastController();
    final opened = <Uri>[];
    final checker = UpdateChecker(
      toast: toast,
      installedVersion: () async => '0.2.2',
      fetchRelease: () async => {
        'tag_name': 'v0.3.0',
        'html_url': 'https://github.com/ferforastieri/siao/releases/tag/v0.3.0',
        'assets': [
          {
            'name': 'app-release.apk',
            'browser_download_url':
                'https://github.com/ferforastieri/siao/releases/download/v0.3.0/app-release.apk',
          },
        ],
      },
      openLink: (uri) async {
        opened.add(uri);
        return true;
      },
    );

    expect(checker.updateAvailable, isFalse);
    await checker.check();
    expect(checker.updateAvailable, isTrue);
    expect(checker.latestRelease?.version, '0.3.0');

    expect(await checker.downloadUpdate(), isTrue);
    expect(opened, hasLength(1));
    expect(opened.single.toString(), endsWith('app-release.apk'));
    checker.dispose();
  });
}
