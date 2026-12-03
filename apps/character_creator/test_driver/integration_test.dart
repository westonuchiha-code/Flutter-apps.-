// Runs integration tests with `flutter drive` (profile builds: asserts
// off, as in the owner's builds):
//   flutter drive --profile -d windows --driver=test_driver/integration_test.dart \
//     --target=integration_test/visible_test.dart
import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver();
