import 'get_interface.dart';

/// The concrete side of [GetInterface]; auxiliary packages extend it through
/// extensions, exactly like in GetX.
class _GetImpl extends GetInterface {}

/// The global entry point of the core: `Get.log`, `Get.isLogEnable`,
/// `Get.smartManagement`, plus every extension your packages register.
// ignore: non_constant_identifier_names
final Get = _GetImpl();
