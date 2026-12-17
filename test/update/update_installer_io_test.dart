import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/update_target.dart';
import 'package:gift_ledger/services/update/update_installer.dart';
import 'package:gift_ledger/services/update/update_installer_io.dart';
import 'package:open_filex/open_filex.dart';

class _FakeDio extends DioForNative {
  _FakeDio({
    this.onDownload,
  }) : super();

  final Future<Response<dynamic>> Function(
    String urlPath,
    String savePath,
    Options? options,
    bool deleteOnError,
    CancelToken? cancelToken,
  )? onDownload;

  Options? lastOptions;
  String? lastUrlPath;
  String? lastSavePath;
  bool? lastDeleteOnError;

  @override
  Future<Response<dynamic>> download(
    String urlPath,
    dynamic savePath, {
    ProgressCallback? onReceiveProgress,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    bool deleteOnError = true,
    FileAccessMode fileAccessMode = FileAccessMode.write,
    String lengthHeader = Headers.contentLengthHeader,
    Object? data,
    Options? options,
  }) async {
    lastUrlPath = urlPath;
    lastSavePath = savePath as String;
    lastOptions = options;
    lastDeleteOnError = deleteOnError;

    final response = await onDownload?.call(
      urlPath,
      lastSavePath!,
      options,
      deleteOnError,
      cancelToken,
    );
    return response ??
        Response<dynamic>(
          requestOptions: RequestOptions(path: urlPath),
        );
  }
}

UpdateTarget _buildTarget({
  String? downloadUrl = 'https://example.com/gift_ledger.apk',
  String? sha256,
  String? version = '1.3.0',
  String? packageType = 'apk',
}) {
  return UpdateTarget(
    channel: UpdateChannel.stable,
    platform: UpdatePlatform.android,
    version: version,
    buildNumber: 1300,
    downloadUrl: downloadUrl,
    sha256: sha256 ??
        'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
    packageType: packageType,
  );
}

void main() {
  group('IoUpdateInstaller', () {
    test('更新包信息缺失时立即报错', () async {
      final tempDir = await Directory.systemTemp.createTemp('installer-test');
      final installer = IoUpdateInstaller(
        dio: _FakeDio(),
        directoryProvider: () async => tempDir,
      );

      await expectLater(
        installer.downloadAndOpen(
          _buildTarget(
            downloadUrl: null,
          ),
        ),
        throwsA(
          isA<UpdateInstallerException>().having(
            (error) => error.message,
            'message',
            '更新包信息不完整，暂时无法开始安装。',
          ),
        ),
      );
    });

    test('可主动检查安装权限并拉起权限页', () async {
      final tempDir = await Directory.systemTemp.createTemp('installer-test');
      var requestCalls = 0;
      final installer = IoUpdateInstaller(
        dio: _FakeDio(),
        directoryProvider: () async => tempDir,
        installPermissionChecker: () async => false,
        installPermissionRequester: () async {
          requestCalls += 1;
          return true;
        },
      );

      expect(await installer.canInstallPackages(), isFalse);
      expect(await installer.requestInstallPermission(), isTrue);
      expect(requestCalls, 1);
    });

    test('下载超时时会带超时配置并返回明确错误', () async {
      final tempDir = await Directory.systemTemp.createTemp('installer-test');
      final dio = _FakeDio(
        onDownload: (urlPath, _, __, ___, ____) async {
          throw DioException.receiveTimeout(
            timeout: const Duration(seconds: 1),
            requestOptions: RequestOptions(path: urlPath),
          );
        },
      );
      final installer = IoUpdateInstaller(
        dio: dio,
        directoryProvider: () async => tempDir,
      );

      await expectLater(
        installer.downloadAndOpen(_buildTarget()),
        throwsA(
          isA<UpdateInstallerException>().having(
            (error) => error.message,
            'message',
            '下载更新包超时，请检查网络后重试。',
          ),
        ),
      );

      expect(dio.lastDeleteOnError, isTrue);
      expect(dio.lastOptions?.connectTimeout, const Duration(seconds: 15));
      expect(dio.lastOptions?.sendTimeout, const Duration(seconds: 15));
      expect(dio.lastOptions?.receiveTimeout, const Duration(seconds: 45));
      expect(dio.lastOptions?.followRedirects, isTrue);
      expect(dio.lastOptions?.maxRedirects, 5);
      expect(dio.lastOptions?.headers?['User-Agent'], 'GiftLedgerApp/1.0');
    });

    test('总下载超时会返回应用内错误，不再回退到浏览器', () async {
      final tempDir = await Directory.systemTemp.createTemp('installer-test');
      final dio = _FakeDio(
        onDownload: (urlPath, _, __, ___, cancelToken) async {
          final cancelError = await cancelToken!.whenCancel;
          throw cancelError;
        },
      );
      final installer = IoUpdateInstaller(
        dio: dio,
        directoryProvider: () async => tempDir,
        downloadTotalTimeout: const Duration(milliseconds: 10),
      );

      await expectLater(
        installer.downloadAndOpen(_buildTarget()),
        throwsA(
          isA<UpdateInstallerException>().having(
            (error) => error.message,
            'message',
            '下载更新包超时，请检查网络后重试。',
          ),
        ),
      );
    });

    test('持续收到下载进度时不会因为总超时提前失败', () async {
      final tempDir = await Directory.systemTemp.createTemp('installer-test');
      final content = utf8.encode('gift-ledger');
      final expectedSha256 = crypto.sha256.convert(content).toString();
      final installer = IoUpdateInstaller(
        dio: _FakeDio(),
        directoryProvider: () async => tempDir,
        fileOpener: (_) async => OpenResult(
          type: ResultType.done,
          message: 'done',
        ),
        downloadTotalTimeout: const Duration(milliseconds: 40),
        downloader: ({
          required Dio dio,
          required String url,
          required String savePath,
          required bool deleteOnError,
          required Options options,
          required CancelToken cancelToken,
          ProgressCallback? onReceiveProgress,
        }) async {
          onReceiveProgress?.call(1, 3);
          await Future<void>.delayed(const Duration(milliseconds: 20));
          onReceiveProgress?.call(2, 3);
          await Future<void>.delayed(const Duration(milliseconds: 20));
          onReceiveProgress?.call(3, 3);
          final file = File(savePath);
          await file.parent.create(recursive: true);
          await file.writeAsBytes(content);
        },
      );

      final result = await installer.downloadAndOpen(
        _buildTarget(
          sha256: expectedSha256,
        ),
      );

      expect(result.didOpen, isTrue);
      expect(result.savePath, contains('gift_ledger_update_1.3.0.apk'));
      expect(result.message, '已打开系统安装器，请按提示完成更新。');
    });

    test('下载时会透传进度回调', () async {
      final tempDir = await Directory.systemTemp.createTemp('installer-test');
      final content = utf8.encode('gift-ledger');
      final expectedSha256 = crypto.sha256.convert(content).toString();
      DownloadProgress? lastProgress;
      final installer = IoUpdateInstaller(
        dio: _FakeDio(),
        directoryProvider: () async => tempDir,
        fileOpener: (_) async => OpenResult(
          type: ResultType.done,
          message: 'done',
        ),
        downloader: ({
          required Dio dio,
          required String url,
          required String savePath,
          required bool deleteOnError,
          required Options options,
          required CancelToken cancelToken,
          ProgressCallback? onReceiveProgress,
        }) async {
          onReceiveProgress?.call(64, 128);
          final file = File(savePath);
          await file.parent.create(recursive: true);
          await file.writeAsBytes(content);
        },
      );

      await installer.downloadAndOpen(
        _buildTarget(sha256: expectedSha256),
        onProgress: (progress) {
          lastProgress = progress;
        },
      );

      expect(lastProgress, isNotNull);
      expect(lastProgress!.receivedBytes, 64);
      expect(lastProgress!.totalBytes, 128);
      expect(lastProgress!.fraction, 0.5);
    });

    test('安装包校验失败时会删除临时文件', () async {
      final tempDir = await Directory.systemTemp.createTemp('installer-test');
      final dio = _FakeDio(
        onDownload: (_, savePath, __, ___, ____) async {
          final file = File(savePath);
          await file.parent.create(recursive: true);
          await file.writeAsBytes(const <int>[1, 2, 3, 4]);
          return Response<void>(
            requestOptions: RequestOptions(path: 'https://example.com'),
          );
        },
      );
      final installer = IoUpdateInstaller(
        dio: dio,
        directoryProvider: () async => tempDir,
      );

      await expectLater(
        installer.downloadAndOpen(
          _buildTarget(
            sha256:
                'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          ),
        ),
        throwsA(
          isA<UpdateInstallerException>().having(
            (error) => error.message,
            'message',
            '安装包校验失败，请重新检查更新后再试。',
          ),
        ),
      );

      expect(dio.lastSavePath, isNotNull);
      expect(File(dio.lastSavePath!).existsSync(), isFalse);
    });

    test('安装器打开失败时返回明确错误', () async {
      final tempDir = await Directory.systemTemp.createTemp('installer-test');
      final content = utf8.encode('gift-ledger');
      final expectedSha256 = crypto.sha256.convert(content).toString();
      final dio = _FakeDio(
        onDownload: (_, savePath, __, ___, ____) async {
          final file = File(savePath);
          await file.parent.create(recursive: true);
          await file.writeAsBytes(content);
          return Response<void>(
            requestOptions: RequestOptions(path: 'https://example.com'),
          );
        },
      );
      final installer = IoUpdateInstaller(
        dio: dio,
        directoryProvider: () async => tempDir,
        fileOpener: (_) async => OpenResult(
          type: ResultType.error,
          message: 'File opened incorrectly。',
        ),
      );

      await expectLater(
        installer.downloadAndOpen(
          _buildTarget(
            sha256: expectedSha256,
          ),
        ),
        throwsA(
          isA<UpdateInstallerException>().having(
            (error) => error.message,
            'message',
            '无法打开系统安装器：File opened incorrectly。',
          ),
        ),
      );
    });

    test('GitHub Release 优先使用镜像，镜像失败后回退直连并完成校验', () async {
      final tempDir = await Directory.systemTemp.createTemp('installer-test');
      final content = utf8.encode('gift-ledger');
      final expectedSha256 = crypto.sha256.convert(content).toString();
      const directUrl =
          'https://github.com/final00000000/Gift_Ledger/releases/download/v1.5.2/gift_ledger-stable-android-v1.5.2-build1050299-arm64-v8a.apk';
      const mirrorPrefix = 'https://mirror.example/';
      final attemptedUrls = <String>[];
      final installer = IoUpdateInstaller(
        dio: _FakeDio(),
        directoryProvider: () async => tempDir,
        fileOpener: (_) async => OpenResult(
          type: ResultType.done,
          message: 'done',
        ),
        downloadMirrorPrefixes: const [mirrorPrefix],
        downloader: ({
          required Dio dio,
          required String url,
          required String savePath,
          required bool deleteOnError,
          required Options options,
          required CancelToken cancelToken,
          ProgressCallback? onReceiveProgress,
        }) async {
          attemptedUrls.add(url);
          if (url != directUrl) {
            throw DioException.connectionTimeout(
              timeout: const Duration(seconds: 1),
              requestOptions: RequestOptions(path: url),
            );
          }
          await File(savePath).writeAsBytes(content);
          onReceiveProgress?.call(content.length, content.length);
        },
      );

      final result = await installer.downloadAndOpen(
        _buildTarget(
          downloadUrl: directUrl,
          sha256: expectedSha256,
        ),
      );

      expect(result.didOpen, isTrue);
      expect(attemptedUrls, ['$mirrorPrefix$directUrl', directUrl]);
    });

    test('GitHub 镜像内容校验失败时会回退直连并成功安装', () async {
      final tempDir = await Directory.systemTemp.createTemp('installer-test');
      final content = utf8.encode('gift-ledger');
      final expectedSha256 = crypto.sha256.convert(content).toString();
      const directUrl =
          'https://github.com/final00000000/Gift_Ledger/releases/download/v1.5.2/gift_ledger-stable-windows-v1.5.2-build1050299-setup.exe';
      const mirrorPrefix = 'https://mirror.example';
      final attemptedUrls = <String>[];
      final installer = IoUpdateInstaller(
        dio: _FakeDio(),
        directoryProvider: () async => tempDir,
        fileOpener: (_) async => OpenResult(
          type: ResultType.done,
          message: 'done',
        ),
        downloadMirrorPrefixes: const [mirrorPrefix],
        downloader: ({
          required Dio dio,
          required String url,
          required String savePath,
          required bool deleteOnError,
          required Options options,
          required CancelToken cancelToken,
          ProgressCallback? onReceiveProgress,
        }) async {
          attemptedUrls.add(url);
          final file = File(savePath);
          await file.parent.create(recursive: true);
          if (url != directUrl) {
            await file.writeAsBytes(const <int>[1, 2, 3, 4]);
          } else {
            await file.writeAsBytes(content);
          }
        },
      );

      final result = await installer.downloadAndOpen(
        _buildTarget(
          downloadUrl: directUrl,
          sha256: expectedSha256,
          packageType: 'exe',
        ),
      );

      expect(result.didOpen, isTrue);
      expect(result.savePath, endsWith('gift_ledger_update_1.3.0.exe'));
      expect(attemptedUrls, ['$mirrorPrefix/$directUrl', directUrl]);
    });

    test('非 GitHub 地址不会追加镜像且只请求一次', () async {
      final tempDir = await Directory.systemTemp.createTemp('installer-test');
      final attemptedUrls = <String>[];
      final installer = IoUpdateInstaller(
        dio: _FakeDio(),
        directoryProvider: () async => tempDir,
        downloadMirrorPrefixes: const ['https://mirror.example/'],
        downloader: ({
          required Dio dio,
          required String url,
          required String savePath,
          required bool deleteOnError,
          required Options options,
          required CancelToken cancelToken,
          ProgressCallback? onReceiveProgress,
        }) async {
          attemptedUrls.add(url);
          throw DioException.connectionTimeout(
            timeout: const Duration(seconds: 1),
            requestOptions: RequestOptions(path: url),
          );
        },
      );

      await expectLater(
        installer.downloadAndOpen(_buildTarget()),
        throwsA(
          isA<UpdateInstallerException>().having(
            (error) => error.message,
            'message',
            '下载更新包超时，请检查网络后重试。',
          ),
        ),
      );
      expect(attemptedUrls, ['https://example.com/gift_ledger.apk']);
    });
  });
}
