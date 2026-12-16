import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/services/connectivity_service.dart';

void main() {
  test('any network counts as online', () {
    expect(
      ConnectivityPlusService.hasNetwork([ConnectivityResult.wifi]),
      isTrue,
    );
    expect(
      ConnectivityPlusService.hasNetwork([
        ConnectivityResult.mobile,
        ConnectivityResult.vpn,
      ]),
      isTrue,
    );
  });

  test('no network is offline', () {
    expect(
      ConnectivityPlusService.hasNetwork([ConnectivityResult.none]),
      isFalse,
    );
    expect(ConnectivityPlusService.hasNetwork([]), isFalse);
  });
}
