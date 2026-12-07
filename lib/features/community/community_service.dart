import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'community_models.dart';

class CommunityService {
  final String uid;

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CommunityService({required this.uid});

  factory CommunityService.forCurrentUser() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || !user.emailVerified) {
      throw StateError('Debes iniciar sesión y verificar tu correo.');
    }

    return CommunityService(uid: user.uid);
  }

  static const _server = GetOptions(source: Source.server);

  CollectionReference<Map<String, dynamic>> get _profiles =>
      _db.collection('mfSocialProfiles');

  CollectionReference<Map<String, dynamic>> get _links =>
      _db.collection('mfSocialLinks');

  CollectionReference<Map<String, dynamic>> get _blocks =>
      _db.collection('mfSocialBlocks').doc(uid).collection('users');

  // ================================================
  // VALIDACION DE SESION
  // ================================================

  void _checkSession() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || user.uid != uid || !user.emailVerified) {
      throw StateError('La sesión del usuario ha cambiado.');
    }
  }

  void _checkTarget(String target) {
    if (!isValidCommunityId(target) || target == uid) {
      throw ArgumentError('Código de amistad incorrecto.');
    }
  }

  // ================================================
  // PERFIL SOCIAL
  // ================================================

  Future<CommunityProfile?> getMyProfile() async {
    _checkSession();

    final document = await _profiles.doc(uid).get(_server);

    _checkSession();

    final data = document.data();

    if (data == null) return null;

    return CommunityProfile.fromMap(uid, data);
  }

  Future<void> saveAlias(String alias) async {
    _checkSession();

    final name = alias.trim();

    if (name.length < 2 || name.length > 24) {
      throw ArgumentError('El alias debe tener entre 2 y 24 caracteres.');
    }

    final reference = _profiles.doc(uid);

    await _db.runTransaction<void>((transaction) async {
      _checkSession();

      final snapshot = await transaction.get(reference);

      if (snapshot.exists) {
        transaction.update(reference, {'alias': name});
      } else {
        final profile = CommunityProfile(uid: uid, alias: name);

        transaction.set(reference, profile.toMap());
      }
    });

    _checkSession();
  }

  Future<void> disableProfile() async {
    _checkSession();

    await _profiles.doc(uid).delete();

    _checkSession();
  }

  // ================================================
  // BUSQUEDA DE PERFILES
  // ================================================

  Future<CommunityProfile?> findProfile(String code) async {
    _checkSession();

    final target = code.trim();

    _checkTarget(target);

    final document = await _profiles.doc(target).get(_server);

    _checkSession();

    final data = document.data();

    if (data == null) return null;

    return CommunityProfile.fromMap(document.id, data);
  }

  Future<CommunityProfile?> _readVisibleProfile(String target) async {
    try {
      return await findProfile(target);
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        return null;
      }

      rethrow;
    }
  }

  // ================================================
  // SOLICITUDES DE AMISTAD
  // ================================================

  Future<void> sendRequest(String target) async {
    _checkSession();

    _checkTarget(target);

    final link = CommunityLink(
      id: friendshipId(uid, target),
      from: uid,
      to: target,
      status: FriendshipStatus.pending,
    );

    await _links.doc(link.id).set(link.toMap());

    _checkSession();
  }

  Future<void> acceptRequest(CommunityLink link) async {
    _checkSession();

    if (!link.isIncoming(uid)) {
      throw StateError('No puedes aceptar esta solicitud.');
    }

    await _links.doc(link.id).update({
      'status': FriendshipStatus.accepted.name,
    });

    _checkSession();
  }

  Future<void> removeRelationship(CommunityLink link) async {
    _checkSession();

    link.otherUid(uid);

    await _links.doc(link.id).delete();

    _checkSession();
  }

  // ================================================
  // BLOQUEAR Y DESBLOQUEAR USUARIOS
  // ================================================

  Future<void> blockUser(String target) async {
    _checkSession();

    _checkTarget(target);

    final batch = _db.batch();

    batch.set(_blocks.doc(target), {'blocked': true});

    batch.delete(_links.doc(friendshipId(uid, target)));

    await batch.commit();

    _checkSession();
  }

  Future<void> unblockUser(String target) async {
    _checkSession();

    _checkTarget(target);

    await _blocks.doc(target).delete();

    _checkSession();
  }

  // ================================================
  // COMPARTIR INSIGNIAS
  // ================================================

  Future<void> shareBadge(String badgeId) async {
    _checkSession();

    if (badgeId.isNotEmpty && !communityBadges.containsKey(badgeId)) {
      throw ArgumentError('Insignia no reconocida.');
    }

    await _profiles.doc(uid).update({'badge': badgeId});

    _checkSession();
  }

  // ================================================
  // PARTICIPAR EN EL DESAFIO SEMANAL
  // ================================================

  Future<void> joinChallenge() async {
    _checkSession();

    final reference = _profiles.doc(uid);

    final week = communityWeekKey(DateTime.now());

    await _db.runTransaction<void>((transaction) async {
      _checkSession();

      final snapshot = await transaction.get(reference);

      final data = snapshot.data();

      if (data == null) {
        throw StateError('Primero crea tu perfil social.');
      }

      if (data['challengeWeek'] == week) {
        return;
      }

      transaction.update(reference, {
        'challengeWeek': week,
        'challengeDays': <int>[],
      });
    });

    _checkSession();
  }

  // ================================================
  // REGISTRAR PARTICIPACION DIARIA
  // ================================================

  Future<void> checkInToday() async {
    _checkSession();

    final now = DateTime.now();

    final week = communityWeekKey(now);

    final reference = _profiles.doc(uid);

    await _db.runTransaction<void>((transaction) async {
      _checkSession();

      final snapshot = await transaction.get(reference);

      final data = snapshot.data();

      if (data == null || data['challengeWeek'] != week) {
        throw StateError('Primero participa en el desafío de esta semana.');
      }

      final profile = CommunityProfile.fromMap(uid, data);

      final days = <int>{...profile.challengeDays, now.weekday}.toList()
        ..sort();

      transaction.update(reference, {'challengeDays': days});
    });

    _checkSession();
  }

  Future<void> leaveChallenge() async {
    _checkSession();

    await _profiles.doc(uid).update({
      'challengeWeek': '',
      'challengeDays': <int>[],
    });

    _checkSession();
  }

  // ================================================
  // CARGAR TODA LA COMUNIDAD
  // ================================================

  Future<CommunityData> load() async {
    _checkSession();

    final me = await getMyProfile();

    final results = await Future.wait<QuerySnapshot<Map<String, dynamic>>>([
      _links.where('from', isEqualTo: uid).limit(30).get(_server),

      _links.where('to', isEqualTo: uid).limit(30).get(_server),

      _blocks.get(_server),
    ]);

    _checkSession();

    // Obtener usuarios bloqueados.

    final blocked = results[2].docs.map((document) => document.id).toSet();

    // Unificar solicitudes y amistades.

    final documents = {
      for (final document in results[0].docs) document.id: document,

      for (final document in results[1].docs) document.id: document,
    };

    final links = documents.values.map((document) {
      return CommunityLink.fromMap(document.id, document.data());
    }).toList();

    // Obtener identificadores visibles.

    final targetIds = links
        .map((link) => link.otherUid(uid))
        .where((target) => !blocked.contains(target))
        .toSet();

    // Recuperar perfiles disponibles.

    final visible = await Future.wait(targetIds.map(_readVisibleProfile));

    _checkSession();

    // ============================================
    // CORRECCION DE PERFILES NULOS
    // ============================================

    final profiles = <String, CommunityProfile>{};

    for (final profile in visible) {
      if (profile != null) {
        profiles[profile.uid] = profile;
      }
    }

    // ============================================
    // DEVOLVER INFORMACION DE LA COMUNIDAD
    // ============================================

    return CommunityData(
      me: me,
      links: links,
      profiles: profiles,
      blocked: blocked,
      limited: results[0].docs.length >= 30 || results[1].docs.length >= 30,
    );
  }
}
