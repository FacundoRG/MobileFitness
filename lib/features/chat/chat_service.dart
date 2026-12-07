import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'chat_models.dart';

// ==================================================
// MOBILEFITNESS SOCIAL
// SERVICIO DE MENSAJERIA PRIVADA
// ==================================================

class ChatService {
  final String uid;

  final _auth = FirebaseAuth.instance;

  final _db = FirebaseFirestore.instance;

  final _storage = const FlutterSecureStorage();

  static const _server = GetOptions(
    source: Source.server,
  );

  ChatService({
    required this.uid,
  }) {
    if (!isValidChatUid(uid)) {
      throw ArgumentError(
        'Identificador de usuario incorrecto.',
      );
    }
  }

  static String readStorageKey(String uid) {
    return 'mf_chat_read_v1_$uid';
  }

  // ================================================
  // CONTROL DE SESION
  // ================================================

  void _checkSession() {
    final user = _auth.currentUser;

    if (user == null ||
        user.uid != uid ||
        !user.emailVerified) {
      throw const ChatAccessException(
        'La sesión ya no está disponible.',
      );
    }
  }

  void _checkFriend(ChatFriend friend) {
    _checkSession();

    if (!isValidChatUid(friend.uid) ||
        friend.uid == uid ||
        friend.linkId !=
            chatLinkId(uid, friend.uid)) {
      throw const ChatAccessException(
        'Conversación no válida.',
      );
    }
  }

  // ================================================
  // REFERENCIAS DE FIRESTORE
  // ================================================

  CollectionReference<Map<String, dynamic>>
  get _links =>
      _db.collection('mfSocialLinks');

  CollectionReference<Map<String, dynamic>>
  get _profiles =>
      _db.collection('mfSocialProfiles');

  CollectionReference<Map<String, dynamic>>
  _messages(ChatFriend friend) {
    _checkFriend(friend);

    return _db
        .collection('mfChats')
        .doc(friend.linkId)
        .collection('messages');
  }

  DocumentReference<Map<String, dynamic>>
  _blockRef(ChatFriend friend) {
    return _db
        .collection('mfSocialBlocks')
        .doc(uid)
        .collection('users')
        .doc(friend.uid);
  }

  // ================================================
  // CONVERTIR DOCUMENTOS EN MENSAJES
  // ================================================

  ChatMessage _parseMessage(
      DocumentSnapshot<Map<String, dynamic>> document,
      ) {
    final data = document.data();

    if (data == null) {
      throw const FormatException(
        'Mensaje no disponible.',
      );
    }

    final sender = data['senderUid'];
    final text = data['text'];
    final createdAt = data['createdAt'];

    if (sender is! String ||
        !isValidChatUid(sender) ||
        text is! String ||
        text.trim().isEmpty ||
        createdAt is! Timestamp) {
      throw const FormatException(
        'Formato de mensaje incorrecto.',
      );
    }

    return ChatMessage(
      id: document.id,
      senderUid: sender,
      text: text,
      createdAt: createdAt.toDate(),
    );
  }

  // ================================================
  // VALIDAR AMISTAD EXISTENTE
  // ================================================

  void _requireAccepted(
      DocumentSnapshot<Map<String, dynamic>> snapshot,
      ChatFriend friend,
      ) {
    _checkFriend(friend);

    final data = snapshot.data();

    if (data == null ||
        data['status'] != 'accepted') {
      throw const ChatAccessException(
        'La amistad ya no está disponible.',
      );
    }

    final from = data['from'];
    final to = data['to'];

    final valid =
        (from == uid && to == friend.uid) ||
            (from == friend.uid && to == uid);

    if (!valid) {
      throw const ChatAccessException(
        'No tienes acceso a esta conversación.',
      );
    }
  }

  // ================================================
  // RECUPERAR AMIGOS ACEPTADOS
  // ================================================

  Future<List<ChatFriend>> loadFriends() async {
    _checkSession();

    final results = await Future.wait([
      _links
          .where('from', isEqualTo: uid)
          .limit(30)
          .get(_server),

      _links
          .where('to', isEqualTo: uid)
          .limit(30)
          .get(_server),
    ]);

    _checkSession();

    final documents =
    <String, QueryDocumentSnapshot<
        Map<String, dynamic>>>{};

    for (final result in results) {
      for (final document in result.docs) {
        documents[document.id] = document;
      }
    }

    final friends = <ChatFriend>[];

    for (final document in documents.values) {
      _checkSession();

      final data = document.data();

      if (data['status'] != 'accepted') {
        continue;
      }

      final from = data['from'];
      final to = data['to'];

      if (from is! String ||
          to is! String ||
          !isValidChatUid(from) ||
          !isValidChatUid(to) ||
          from == to) {
        continue;
      }

      if (from != uid && to != uid) {
        continue;
      }

      final other = from == uid ? to : from;

      if (document.id != chatLinkId(uid, other)) {
        continue;
      }

      try {
        final profile =
        await _profiles.doc(other).get(_server);

        _checkSession();

        final alias = profile.data()?['alias'];

        if (!profile.exists ||
            alias is! String ||
            alias.trim().isEmpty) {
          continue;
        }

        friends.add(
          ChatFriend(
            uid: other,
            alias: alias,
            linkId: document.id,
          ),
        );
      } on FirebaseException catch (error) {
        if (error.code == 'permission-denied') {
          continue;
        }

        rethrow;
      }
    }

    friends.sort(
          (a, b) => a.alias
          .toLowerCase()
          .compareTo(b.alias.toLowerCase()),
    );

    return friends;
  }

  // ================================================
  // RECUPERAR INDICADORES LOCALES DE LECTURA
  // ================================================

  Future<Map<String, String>> _readMarkers() async {
    _checkSession();

    final raw = await _storage.read(
      key: readStorageKey(uid),
    );

    _checkSession();

    if (raw == null) {
      return <String, String>{};
    }

    final decoded = jsonDecode(raw);

    if (decoded is! Map) {
      throw const FormatException(
        'Indicadores de lectura incorrectos.',
      );
    }

    return Map<String, String>.from(decoded);
  }

  Future<void> markRead({
    required ChatFriend friend,
    required String messageId,
  }) async {
    _checkFriend(friend);

    if (messageId.isEmpty) return;

    final markers = await _readMarkers();

    markers[friend.linkId] = messageId;

    _checkSession();

    await _storage.write(
      key: readStorageKey(uid),
      value: jsonEncode(markers),
    );

    _checkSession();
  }

  // ================================================
  // BANDEJA DE CONVERSACIONES
  // ================================================

  Future<List<ChatPreview>> loadInbox() async {
    final friends = await loadFriends();

    final markers = await _readMarkers();

    final previews = await Future.wait(
      friends.map((friend) async {
        try {
          final snapshot = await _messages(friend)
              .orderBy(
            'createdAt',
            descending: true,
          )
              .limit(1)
              .get(_server);

          _checkSession();

          final latest = snapshot.docs.isEmpty
              ? null
              : _parseMessage(snapshot.docs.first);

          return ChatPreview(
            friend: friend,
            latest: latest,
            lastReadId: markers[friend.linkId],
          );
        } on FirebaseException {
          return ChatPreview(
            friend: friend,
            available: false,
          );
        } on FormatException {
          return ChatPreview(
            friend: friend,
            available: false,
          );
        }
      }),
    );

    _checkSession();

    previews.sort((a, b) {
      final first = a.latest?.createdAt;
      final second = b.latest?.createdAt;

      if (first == null && second == null) {
        return a.friend.alias
            .toLowerCase()
            .compareTo(
          b.friend.alias.toLowerCase(),
        );
      }

      if (first == null) return 1;
      if (second == null) return -1;

      return second.compareTo(first);
    });

    return previews;
  }

  // ================================================
  // MENSAJES EN TIEMPO REAL
  // ================================================

  Stream<ChatFeed> watchMessages(
      ChatFriend friend,
      ) {
    _checkFriend(friend);

    return _messages(friend)
        .orderBy(
      'createdAt',
      descending: true,
    )
        .limit(chatHistoryLimit)
        .snapshots(
      includeMetadataChanges: true,
    )
        .map((snapshot) {
      _checkSession();

      final confirmed =
          !snapshot.metadata.isFromCache &&
              !snapshot.metadata.hasPendingWrites;

      // No mostrar mensajes provenientes
      // exclusivamente de cache.

      if (!confirmed) {
        return ChatFeed(
          messages: [],
          confirmed: false,
        );
      }

      return ChatFeed(
        messages: snapshot.docs.map(
          _parseMessage,
        ),
        confirmed: true,
      );
    });
  }

  // ================================================
  // ENVIAR MENSAJE
  // ================================================

  Future<void> send({
    required ChatFriend friend,
    required String text,
  }) async {
    _checkFriend(friend);

    final value = text.trim();

    final error = validateChatText(value);

    if (error != null) {
      throw ChatAccessException(error);
    }

    final reference = _messages(friend).doc();

    final friendship = _links.doc(
      friend.linkId,
    );

    await _db.runTransaction<void>(
          (transaction) async {
        _checkSession();

        final link = await transaction.get(
          friendship,
        );

        _requireAccepted(link, friend);

        transaction.set(
          reference,
          {
            'senderUid': uid,
            'text': value,
            'createdAt':
            FieldValue.serverTimestamp(),
          },
        );
      },
    );

    _checkSession();
  }

  // ================================================
  // DENUNCIAR MENSAJE
  // ================================================

  Future<void> report({
    required ChatFriend friend,
    required ChatMessage message,
    required ChatReportReason reason,
  }) async {
    _checkFriend(friend);

    if (message.senderUid != friend.uid) {
      throw const ChatAccessException(
        'Solo puedes denunciar mensajes recibidos.',
      );
    }

    final messageRef =
    _messages(friend).doc(message.id);

    final reportRef = _db
        .collection('mfChatReports')
        .doc(friend.linkId)
        .collection('messages')
        .doc(message.id)
        .collection('reports')
        .doc(uid);

    await _db.runTransaction<void>(
          (transaction) async {
        _checkSession();

        final original = await transaction.get(
          messageRef,
        );

        final originalMessage =
        _parseMessage(original);

        if (originalMessage.senderUid !=
            friend.uid) {
          throw const ChatAccessException(
            'El mensaje ya no está disponible.',
          );
        }

        transaction.set(
          reportRef,
          {
            'reporterUid': uid,

            'senderUid':
            originalMessage.senderUid,

            'text': originalMessage.text,

            'reason': reason.name,

            'createdAt':
            FieldValue.serverTimestamp(),
          },
        );
      },
    );

    _checkSession();
  }

  // ================================================
  // BLOQUEAR Y ELIMINAR AMISTAD
  // ================================================

  Future<void> block(
      ChatFriend friend,
      ) async {
    _checkFriend(friend);

    final link = _links.doc(friend.linkId);

    final block = _blockRef(friend);

    await _db.runTransaction<void>(
          (transaction) async {
        _checkSession();

        final friendship = await transaction.get(
          link,
        );

        _requireAccepted(
          friendship,
          friend,
        );

        transaction.set(
          block,
          {'blocked': true},
        );

        transaction.delete(link);
      },
    );

    _checkSession();
  }

  // ================================================
  // LIMPIEZA LOCAL
  // ================================================

  Future<void> deleteReadMarkers() async {
    _checkSession();

    await _storage.delete(
      key: readStorageKey(uid),
    );
  }
}