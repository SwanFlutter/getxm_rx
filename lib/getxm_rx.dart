/// Fast, dependency-light reactive state for Dart and Flutter.
///
/// The state-management core of GetX (`get_x_master`), merged into a single
/// standalone package:
///
/// - **get_core**: the [Get] entry point, [GetInterface], [SmartManagement],
///   the [LogWriterCallback] plumbing and the shared typedefs.
/// - **rx**: `Rx` values, reactive collections, the synchronous [GetStream]
///   and the workers (`ever`, `once`, `debounce`, `interval`).
///
/// The library has no Flutter dependency and no external dependency beyond
/// `package:meta`, so it can be used from a Flutter app, a Dart server or a
/// CLI. The Flutter-only members of the original `get_core`
/// (`Engine`, `routerDelegate`, `routeInformationParser`) live in the Flutter
/// layer, not here.
///
/// To route worker diagnostics through the core logger:
///
/// ```dart
/// RxLogger.logger = (message) => Get.log(message);
/// ```
library;

export 'src/get_core/get_interface.dart';
export 'src/get_core/get_main.dart';
export 'src/get_core/log.dart';
export 'src/get_core/smart_management.dart';
export 'src/get_core/typedefs.dart';
export 'src/rx_stream/rx_stream.dart';
export 'src/rx_typedefs/rx_typedefs.dart';
export 'src/rx_types/rx_types.dart';
export 'src/rx_workers/rx_workers.dart';
