import 'package:flutter/services.dart';

/// One change of the archive: "posted", "updated" when a photo was attached,
/// "recalled". Or "listener", which is none.
class ArchiveEvent {
  final String kind;

  /// The ids of what changed, or is gone; null when it could be anything.
  final Set<int>? rows;

  const ArchiveEvent(this.kind, [this.rows]);

  factory ArchiveEvent.of(Map<Object?, Object?> event) =>
      ArchiveEvent('${event['event']}', (event['ids'] as List<Object?>?)?.cast<int>().toSet());

  /// The listener was bound or dropped by Android.
  bool get isListener => kind == 'listener';
}

/// Live updates from the native listener.
///
/// The archive used to be read once per screen and never again, so anything
/// that arrived while the app was open stayed invisible until a cold start.
class NotificationEvents {
  NotificationEvents._();

  static const _channel = EventChannel('com.example.notification_keeper/events');

  static Stream<ArchiveEvent> get stream =>
      _channel.receiveBroadcastStream().map((event) => ArchiveEvent.of(event as Map<Object?, Object?>));
}
