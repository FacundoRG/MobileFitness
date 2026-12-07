// ==================================================
// MOBILEFITNESS SOCIAL
// MODELOS DE MENSAJERIA PRIVADA
// ==================================================

const chatMessageLimit = 500;

const chatHistoryLimit = 50;

bool isValidChatUid(String uid) {
  return RegExp(
    r'^[A-Za-z0-9_-]{1,128}$',
  ).hasMatch(uid);
}

// ==================================================
// IDENTIFICADOR CANONICO DE AMISTAD
// ==================================================

String chatLinkId(String first, String second) {
  if (!isValidChatUid(first) ||
      !isValidChatUid(second) ||
      first == second) {
    throw ArgumentError(
      'Identificadores de amistad incorrectos.',
    );
  }

  final ids = [first, second]..sort();

  return ids.join(':');
}

// ==================================================
// VALIDACION DE MENSAJES
// ==================================================

String normalizeChatText(String text) {
  var value = text.toLowerCase();

  const accents = {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
  };

  for (final entry in accents.entries) {
    value = value.replaceAll(
      entry.key,
      entry.value,
    );
  }

  return value;
}

bool containsBasicInsult(String text) {
  final normalized = normalizeChatText(text);

  final words = normalized.split(
    RegExp(r'[^a-z0-9]+'),
  );

  const blockedWords = {
    'idiota',
    'imbecil',
    'estupido',
    'estupida',
  };

  return words.any(blockedWords.contains);
}

String? validateChatText(String text) {
  final value = text.trim();

  if (value.isEmpty) {
    return 'Escribe un mensaje.';
  }

  if (value.length > chatMessageLimit) {
    return 'Máximo $chatMessageLimit caracteres.';
  }

  if (containsBasicInsult(value)) {
    return 'Revisa tu mensaje e intenta expresarte '
        'de manera respetuosa.';
  }

  return null;
}

// ==================================================
// MOTIVOS DE DENUNCIA
// ==================================================

enum ChatReportReason {
  harassment,
  threats,
  spam,
  inappropriate,
  other,
}

extension ChatReportReasonInfo on ChatReportReason {
  String get label => switch (this) {
    ChatReportReason.harassment =>
    'Acoso o insultos',

    ChatReportReason.threats =>
    'Amenazas',

    ChatReportReason.spam =>
    'Spam o mensajes no deseados',

    ChatReportReason.inappropriate =>
    'Contenido inapropiado',

    ChatReportReason.other =>
    'Otro motivo',
  };
}

// ==================================================
// AMIGO DISPONIBLE PARA EL CHAT
// ==================================================

class ChatFriend {
  final String uid;

  final String alias;

  final String linkId;

  const ChatFriend({
    required this.uid,
    required this.alias,
    required this.linkId,
  });

  String get initial {
    final text = alias.trim();

    if (text.isEmpty) {
      return 'A';
    }

    return String.fromCharCode(
      text.runes.first,
    ).toUpperCase();
  }
}

// ==================================================
// MENSAJE
// ==================================================

class ChatMessage {
  final String id;

  final String senderUid;

  final String text;

  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.senderUid,
    required this.text,
    required this.createdAt,
  });

  bool isMine(String uid) {
    return senderUid == uid;
  }

  String get timeLabel {
    final local = createdAt.toLocal();

    final hour = local.hour
        .toString()
        .padLeft(2, '0');

    final minute = local.minute
        .toString()
        .padLeft(2, '0');

    return '$hour:$minute';
  }

  String get dateLabel {
    final local = createdAt.toLocal();

    final day = local.day
        .toString()
        .padLeft(2, '0');

    final month = local.month
        .toString()
        .padLeft(2, '0');

    return '$day/$month/${local.year}';
  }
}

// ==================================================
// VISTA PREVIA DE LA CONVERSACION
// ==================================================

class ChatPreview {
  final ChatFriend friend;

  final ChatMessage? latest;

  final String? lastReadId;

  final bool available;

  const ChatPreview({
    required this.friend,
    this.latest,
    this.lastReadId,
    this.available = true,
  });

  bool hasUnread(String uid) {
    final message = latest;

    return available &&
        message != null &&
        !message.isMine(uid) &&
        message.id != lastReadId;
  }
}

// ==================================================
// ESTADO DE UNA CONSULTA
// ==================================================

class ChatFeed {
  final List<ChatMessage> messages;

  final bool confirmed;

  ChatFeed({
    required Iterable<ChatMessage> messages,
    required this.confirmed,
  }) : messages = List.unmodifiable(messages);
}

// ==================================================
// MENSAJES DE ERROR
// ==================================================

class ChatAccessException implements Exception {
  final String message;

  const ChatAccessException(this.message);

  @override
  String toString() => message;
}