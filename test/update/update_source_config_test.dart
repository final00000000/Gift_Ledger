import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/update/update_repository.dart';

void main() {
  test('正式更新源默认指向仓库实际主分支', () {
    expect(UpdateRepository.productionManifestRef, 'master');
    expect(UpdateRepository.productionManifestPath,
        'releases/update-manifest.json');
  });

  test('各下载入口保持相同更新分支和清单路径', () {
    const ref = UpdateRepository.useTestingManifest
        ? UpdateRepository.testingManifestRef
        : 'master';
    const path = UpdateRepository.useTestingManifest
        ? UpdateRepository.testingManifestPath
        : 'releases/update-manifest.json';
    final api = Uri.parse(UpdateRepository.githubContentsApiUrl);

    expect(api.queryParameters['ref'], ref);
    expect(api.path, '/repos/final00000000/Gift_Ledger/contents/$path');
    expect(UpdateRepository.rawManifestUrl,
        'https://raw.githubusercontent.com/final00000000/Gift_Ledger/$ref/$path');
    expect(UpdateRepository.jsDelivrManifestUrl,
        'https://cdn.jsdelivr.net/gh/final00000000/Gift_Ledger@${Uri.encodeComponent(ref)}/$path');
  });
}
