import 'log.dart';
import 'smart_management.dart';

/// GetInterface allows any auxiliary package to be merged into the "Get"
/// class through extensions.
///
/// It carries the shared configuration of the core: [smartManagement],
/// [isLogEnable] and the [log] writer.
///
/// The Flutter-only members of the original `get_core`
/// (`routerDelegate`, `routeInformationParser` and the `Engine` binding) are
/// intentionally not part of this package: routing and the widget binding
/// belong to the Flutter layer, while this core stays dependency-free so it
/// runs in Flutter apps, Dart servers, CLIs and tests alike.
abstract class GetInterface {
  SmartManagement smartManagement = SmartManagement.full;

  /// Whether non-error messages are written by [log].
  ///
  /// Defaults to `true` outside release builds, mirroring Flutter's
  /// `kDebugMode` without importing the Flutter SDK (`dart.vm.product` is
  /// only `true` in product/release mode, so profile builds keep logging on).
  bool isLogEnable = !_isProduct;

  LogWriterCallback log = defaultLogWriterCallback;
}

const bool _isProduct = bool.fromEnvironment('dart.vm.product');
