import 'package:flutter/services.dart';
import '../../domain/models/bridge_state.dart';

/// Something the bridge was asked for did not come about.
class BridgeException implements Exception {
  /// Without a connection. It is worth trying again.
  final bool isOffline;

  const BridgeException({required this.isOffline});
}

/// The Device Bridge, which lives on the Android side: it also works while no
/// screen of the app is open. Here is only what its own screen asks and tells.
class BridgeRepository {
  const BridgeRepository();

  static const channel = MethodChannel('com.example.notification_keeper/bridge');

  /// False in a build that was made without a server.
  Future<bool> isAvailable() async {
    try {
      return await channel.invokeMethod<bool>('available') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<BridgeState> _step(String method, [Map<String, Object?>? arguments]) async =>
      BridgeState.fromMap((await _ask<Map<Object?, Object?>>(method, arguments))!);

  Future<T?> _ask<T>(String method, [Map<String, Object?>? arguments]) async {
    try {
      return await channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (e) {
      throw BridgeException(isOffline: e.code == 'OFFLINE');
    }
  }

  /// Where things stand. While a pairing is under way, asking also moves it on.
  Future<BridgeState> state() => _step('state');

  /// Asks for a code to show here.
  Future<BridgeState> offer() => _step('offer');

  /// Enters the code the other phone shows.
  Future<BridgeState> join(String code) => _step('join', {'code': code});

  /// The owner says that the numbers are the same.
  Future<BridgeState> confirm() => _step('confirm');

  /// Gives up a pairing, or unpairs.
  Future<BridgeState> leave() => _step('leave');

  /// What this phone is called and does. Not while a pairing is under way.
  Future<BridgeState> describe(String name, {required bool sends, required bool receives}) =>
      _step('describe', {'name': name, 'sends': sends, 'receives': receives});

  /// Sends something to the other phone and waits, up to a minute, to see it arrive.
  Future<BridgeTest> test() async => BridgeTest.values.byName((await _ask<String>('test'))!.toLowerCase());

  Future<BridgeChoice> choice() async =>
      BridgeChoice.fromMap(await _ask<Map<Object?, Object?>>('choice') ?? const {});

  Future<void> choose(BridgeChoice choice) => _ask<Object>('choose', choice.toMap());

  /// Those that Android has not been told to give yet.
  Future<Set<BridgePermission>> missingPermissions() async {
    final granted = await _ask<Map<Object?, Object?>>('permissions') ?? const {};
    return {
      for (final permission in BridgePermission.values)
        if (granted[permission.name.toUpperCase()] == false) permission,
    };
  }

  /// Shows Android's own question. The answer is known once the app is in front again.
  Future<void> ask(BridgePermission permission) => _ask<void>('ask', {'permission': permission.name.toUpperCase()});
}
