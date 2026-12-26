/// How far two phones have come in being paired (see Pairing.kt, which does it).
enum BridgeStage {
  unpaired,

  /// This phone shows a code, for the other one to enter.
  waiting,

  /// They have found each other.
  connecting,

  /// The owner is to compare the number on both screens.
  comparing,

  /// Confirmed here, not on the other phone yet.
  confirmed,
  paired,
  failed;

  /// Something happens on its own from here, as soon as the other phone does its part.
  bool get isUnderWay => this == waiting || this == connecting || this == comparing || this == confirmed;
}

/// Why a pairing came to nothing.
enum BridgeFailure { wrongCode, tooMany, expired, ended, tampered }

/// How a phone of the pair is, as it says itself.
class BridgePhone {
  final String name;
  final bool sends;
  final bool receives;

  /// In percent; null when not known. An iPhone does not tell.
  final int? battery;
  final bool charging;

  const BridgePhone({this.name = '', this.sends = true, this.receives = true, this.battery, this.charging = false});

  factory BridgePhone.fromMap(Map<Object?, Object?> map) => BridgePhone(
        name: map['name'] as String? ?? '',
        sends: map['sends'] != false,
        receives: map['receives'] != false,
        battery: map['battery'] as int?,
        charging: map['charging'] == true,
      );

  /// About to go out, and with it everything that comes from it.
  bool get isRunningOut => !charging && (battery ?? 100) < 15;
}

class BridgeState {
  final BridgeStage stage;

  /// The code to enter on the other phone, and until when it holds.
  final String? code;
  final DateTime? until;

  /// The number that has to be the same on both.
  final String? number;
  final BridgeFailure? failure;

  final BridgePhone self;
  final BridgePhone? peer;

  /// When the other phone was last heard of.
  final DateTime? seen;

  const BridgeState(
    this.stage, {
    this.code,
    this.until,
    this.number,
    this.failure,
    this.self = const BridgePhone(),
    this.peer,
    this.seen,
  });

  factory BridgeState.fromMap(Map<Object?, Object?> map) => BridgeState(
        BridgeStage.values.byName(map['state'] as String),
        code: map['code'] as String?,
        until: _time(map['until']),
        number: map['number'] as String?,
        failure: switch (map['why']) {
          'WRONG_CODE' => BridgeFailure.wrongCode,
          'TOO_MANY' => BridgeFailure.tooMany,
          'EXPIRED' => BridgeFailure.expired,
          'TAMPERED' => BridgeFailure.tampered,
          null => null,
          _ => BridgeFailure.ended,
        },
        self: BridgePhone.fromMap(map['self'] as Map<Object?, Object?>? ?? const {}),
        peer: switch (map['peer']) {
          final Map<Object?, Object?> peer => BridgePhone.fromMap(peer),
          _ => null,
        },
        seen: _time(map['seen']),
      );

  static DateTime? _time(Object? millis) => millis is int ? DateTime.fromMillisecondsSinceEpoch(millis) : null;

  /// A phone checks in every quarter of an hour. Android may put that off, not by this much.
  static const silence = Duration(hours: 1);

  bool isSilent(DateTime now) => seen != null && now.difference(seen!) > silence;

  /// Two that both only send, or both only show, have nothing for each other.
  bool get isIdle {
    final peer = this.peer;
    return peer != null && !(self.sends && peer.receives) && !(peer.sends && self.receives);
  }
}

/// What of this phone goes to the other one (see Choice.kt).
class BridgeChoice {
  final bool sms;

  /// Only an SMS with a one-time code in it.
  final bool codesOnly;
  final bool calls;

  /// Whether [apps] are the ones that go, or the ones that do not.
  final bool onlyListed;
  final Set<String> apps;

  const BridgeChoice({
    this.sms = true,
    this.codesOnly = false,
    this.calls = true,
    this.onlyListed = true,
    this.apps = const {},
  });

  factory BridgeChoice.fromMap(Map<Object?, Object?> map) => BridgeChoice(
        sms: map['sms'] != false,
        codesOnly: map['codesOnly'] == true,
        calls: map['calls'] != false,
        onlyListed: map['onlyListed'] != false,
        apps: {...?(map['apps'] as List<Object?>?)?.cast<String>()},
      );

  Map<String, Object?> toMap() =>
      {'sms': sms, 'codesOnly': codesOnly, 'calls': calls, 'onlyListed': onlyListed, 'apps': apps.toList()};

  BridgeChoice copyWith({bool? sms, bool? codesOnly, bool? calls, bool? onlyListed, Set<String>? apps}) => BridgeChoice(
        sms: sms ?? this.sms,
        codesOnly: codesOnly ?? this.codesOnly,
        calls: calls ?? this.calls,
        onlyListed: onlyListed ?? this.onlyListed,
        apps: apps ?? this.apps,
      );
}

/// What came of a test (see Courier.kt).
enum BridgeTest {
  /// The other phone has it.
  arrived,

  /// The server has it. The other phone has not asked for it yet.
  sent,
  offline,

  /// The phones are no longer paired.
  ended,
}

/// What the bridge needs the owner's leave for (see Permissions.kt).
enum BridgePermission { sms, calls, contacts, battery }
