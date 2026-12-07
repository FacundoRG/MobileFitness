enum FriendshipStatus { pending, accepted }

// ==================================================
// IDENTIFICADORES Y FECHAS
// ==================================================

bool isValidCommunityId(String value) {
  return RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(value);
}

String friendshipId(String first, String second) {
  if (!isValidCommunityId(first) ||
      !isValidCommunityId(second) ||
      first == second) {
    throw ArgumentError('Identificadores de amistad incorrectos.');
  }

  final ids = [first, second]..sort();

  return '${ids[0]}:${ids[1]}';
}

String communityDateKey(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');

  return '$year-$month-$day';
}

DateTime communityWeekStart(DateTime date) {
  return DateTime(date.year, date.month, date.day - (date.weekday - 1));
}

String communityWeekKey(DateTime date) {
  return communityDateKey(communityWeekStart(date));
}

// ==================================================
// INSIGNIAS COMPARTIBLES
// ==================================================

const communityBadges = <String, String>{
  'first_step': 'Primer paso',
  'three_days': 'Pequeños avances',
  'seven_days': 'Constancia',
  'fourteen_days': 'A tu ritmo',
  'water': 'Hidratación',
  'workout': 'En movimiento',
  'nutrition': 'Buen alimento',
  'sleep': 'Tiempo de descanso',
  'habit': 'Mis hábitos',
  'explorer': 'Explorador',
  'balance': 'Equilibrio',
  'experience': 'Superación',
};

// ==================================================
// PERFIL SOCIAL
// ==================================================

class CommunityProfile {
  final String uid;
  final String alias;
  final String badge;
  final String challengeWeek;
  final Set<int> challengeDays;

  CommunityProfile({
    required this.uid,
    required this.alias,
    this.badge = '',
    this.challengeWeek = '',
    Set<int> challengeDays = const {},
  }) : challengeDays = Set.unmodifiable(
         challengeDays.where((day) => day >= 1 && day <= 7),
       );

  String get badgeLabel => communityBadges[badge] ?? 'Sin insignia compartida';

  bool participates(DateTime now) {
    return challengeWeek == communityWeekKey(now);
  }

  int score(DateTime now) {
    if (!participates(now)) return 0;

    return challengeDays.length;
  }

  bool completedToday(DateTime now) {
    return participates(now) && challengeDays.contains(now.weekday);
  }

  Map<String, dynamic> toMap() {
    final days = challengeDays.toList()..sort();

    return {
      'alias': alias,
      'badge': badge,
      'challengeWeek': challengeWeek,
      'challengeDays': days,
    };
  }

  factory CommunityProfile.fromMap(String uid, Map<String, dynamic> data) {
    final rawDays = data['challengeDays'];

    final days = rawDays is List ? rawDays.whereType<int>().toSet() : <int>{};

    final badge = data['badge']?.toString() ?? '';

    return CommunityProfile(
      uid: uid,
      alias: data['alias']?.toString() ?? 'Usuario',
      badge: communityBadges.containsKey(badge) ? badge : '',
      challengeWeek: data['challengeWeek']?.toString() ?? '',
      challengeDays: days,
    );
  }
}

// ==================================================
// SOLICITUDES Y AMISTADES
// ==================================================

class CommunityLink {
  final String id;
  final String from;
  final String to;
  final FriendshipStatus status;

  const CommunityLink({
    required this.id,
    required this.from,
    required this.to,
    required this.status,
  });

  bool get accepted => status == FriendshipStatus.accepted;

  bool isIncoming(String uid) {
    return !accepted && to == uid;
  }

  bool isOutgoing(String uid) {
    return !accepted && from == uid;
  }

  String otherUid(String uid) {
    if (from == uid) return to;
    if (to == uid) return from;

    throw ArgumentError('El usuario no pertenece a esta amistad.');
  }

  Map<String, dynamic> toMap() {
    return {'from': from, 'to': to, 'status': status.name};
  }

  factory CommunityLink.fromMap(String id, Map<String, dynamic> data) {
    final from = data['from'] as String;
    final to = data['to'] as String;

    if (friendshipId(from, to) != id) {
      throw const FormatException('Identificador de amistad incorrecto.');
    }

    final status = FriendshipStatus.values.firstWhere(
      (item) => item.name == data['status'],
    );

    return CommunityLink(id: id, from: from, to: to, status: status);
  }
}

// ==================================================
// ESTADO GENERAL DE LA COMUNIDAD
// ==================================================

class CommunityData {
  final CommunityProfile? me;

  final List<CommunityLink> links;

  final Map<String, CommunityProfile> profiles;

  final Set<String> blocked;

  final bool limited;

  const CommunityData({
    this.me,
    this.links = const [],
    this.profiles = const {},
    this.blocked = const {},
    this.limited = false,
  });

  List<CommunityLink> friends(String uid) {
    return links.where((link) {
      final other = link.otherUid(uid);

      return link.accepted &&
          !blocked.contains(other) &&
          profiles.containsKey(other);
    }).toList();
  }

  List<CommunityLink> incoming(String uid) {
    return links
        .where(
          (link) =>
              link.isIncoming(uid) && !blocked.contains(link.otherUid(uid)),
        )
        .toList();
  }

  List<CommunityLink> outgoing(String uid) {
    return links
        .where(
          (link) =>
              link.isOutgoing(uid) && !blocked.contains(link.otherUid(uid)),
        )
        .toList();
  }

  CommunityLink? relationshipWith(String currentUid, String otherUid) {
    for (final link in links) {
      if (link.otherUid(currentUid) == otherUid) {
        return link;
      }
    }

    return null;
  }

  List<CommunityProfile> ranking(String uid, DateTime now) {
    final participants = <CommunityProfile>[];

    if (me != null && me!.participates(now)) {
      participants.add(me!);
    }

    for (final link in friends(uid)) {
      final other = profiles[link.otherUid(uid)];

      if (other != null && other.participates(now)) {
        participants.add(other);
      }
    }

    participants.sort((a, b) {
      final scoreComparison = b.score(now).compareTo(a.score(now));

      if (scoreComparison != 0) {
        return scoreComparison;
      }

      return a.alias.toLowerCase().compareTo(b.alias.toLowerCase());
    });

    return participants;
  }
}
