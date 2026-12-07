import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_fitness/features/community/community_models.dart';

void main() {
  final now = DateTime(2026, 12, 9);

  CommunityProfile profile(
    String uid, {
    Set<int> days = const <int>{},
    String? week,
  }) {
    return CommunityProfile(
      uid: uid,
      alias: uid,
      challengeWeek: week ?? communityWeekKey(now),
      challengeDays: days,
    );
  }

  CommunityLink link(
    String first,
    String second, {
    FriendshipStatus status = FriendshipStatus.accepted,
  }) {
    return CommunityLink(
      id: friendshipId(first, second),
      from: first,
      to: second,
      status: status,
    );
  }

  test('La amistad utiliza un identificador único', () {
    expect(friendshipId('Joel', 'Facundo'), friendshipId('Facundo', 'Joel'));
  });

  test('No se permite una amistad consigo mismo', () {
    expect(() => friendshipId('Joel', 'Joel'), throwsArgumentError);
  });

  test('Se rechazan identificadores inválidos', () {
    expect(isValidCommunityId('abc123'), isTrue);

    expect(isValidCommunityId(''), isFalse);

    expect(isValidCommunityId('abc/123'), isFalse);

    expect(isValidCommunityId('abc:123'), isFalse);
  });

  test('La semana comienza el lunes', () {
    expect(communityWeekKey(DateTime(2026, 12, 9)), '2026-12-07');

    expect(communityWeekKey(DateTime(2027, 1, 1)), '2026-12-28');
  });

  test('Los días repetidos no duplican puntos', () {
    final repeatedDays = <int>[1, 1, 2, 3, 8, 0];

    final user = profile('Joel', days: repeatedDays.toSet());

    expect(user.score(now), 3);

    expect(user.completedToday(now), isTrue);

    expect(user.challengeDays, equals(<int>{1, 2, 3}));
  });

  test('Los puntos de semanas anteriores no cuentan', () {
    final user = profile(
      'Joel',
      week: '2026-11-30',
      days: <int>{1, 2, 3, 4, 5, 6, 7},
    );

    expect(user.participates(now), isFalse);
    expect(user.score(now), 0);
  });

  test('Se diferencian solicitudes recibidas y enviadas', () {
    final incoming = link('Facundo', 'Joel', status: FriendshipStatus.pending);

    final outgoing = link('Joel', 'Diego', status: FriendshipStatus.pending);

    final data = CommunityData(links: [incoming, outgoing]);

    expect(data.incoming('Joel').single.from, 'Facundo');

    expect(data.outgoing('Joel').single.to, 'Diego');

    expect(data.friends('Joel'), isEmpty);
  });

  test('Los bloqueados no aparecen como amigos visibles', () {
    final data = CommunityData(
      links: [link('Joel', 'Facundo'), link('Joel', 'Diego')],
      profiles: {'Facundo': profile('Facundo'), 'Diego': profile('Diego')},
      blocked: {'Diego'},
    );

    final friends = data.friends('Joel');

    expect(friends.length, 1);

    expect(friends.single.otherUid('Joel'), 'Facundo');
  });

  test('La clasificación solo incluye participantes amigos', () {
    final data = CommunityData(
      me: profile('Joel', days: <int>{1, 2}),
      links: [
        link('Joel', 'Facundo'),
        link('Joel', 'Diego', status: FriendshipStatus.pending),
      ],
      profiles: {
        'Facundo': profile('Facundo', days: <int>{1, 2, 3}),
        'Diego': profile('Diego', days: <int>{1, 2, 3, 4, 5}),
      },
    );

    final ranking = data.ranking('Joel', now);

    expect(ranking.length, 2);
    expect(ranking.first.uid, 'Facundo');
    expect(ranking.last.uid, 'Joel');
  });

  test('El perfil puede recuperarse desde Firestore', () {
    final original = CommunityProfile(
      uid: 'Joel',
      alias: 'Explorador',
      badge: 'first_step',
      challengeWeek: communityWeekKey(now),
      challengeDays: <int>{1, 2, 3},
    );

    final restored = CommunityProfile.fromMap(original.uid, original.toMap());

    expect(restored.alias, 'Explorador');
    expect(restored.badgeLabel, 'Primer paso');
    expect(restored.score(now), 3);
  });
}
