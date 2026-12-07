import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_fitness/features/chat/chat_models.dart';

void main() {
  const friend = ChatFriend(
    uid: 'friend_uid',
    alias: 'Amigo de prueba',
    linkId: 'friend_uid:my_uid',
  );

  final received = ChatMessage(
    id: 'received_message',
    senderUid: 'friend_uid',
    text: 'Hola, ¿cómo estás?',
    createdAt: DateTime(2026, 12, 7, 10, 30),
  );

  // PRUEBA 01

  test('El identificador de amistad es independiente del orden', () {
    expect(
      chatLinkId('user_a', 'user_b'),
      'user_a:user_b',
    );

    expect(
      chatLinkId('user_b', 'user_a'),
      'user_a:user_b',
    );
  });

  // PRUEBA 02

  test('Rechazar identificadores incorrectos', () {
    expect(
          () => chatLinkId('same', 'same'),
      throwsArgumentError,
    );

    expect(
          () => chatLinkId('user/a', 'user_b'),
      throwsArgumentError,
    );

    expect(
          () => chatLinkId('', 'user_b'),
      throwsArgumentError,
    );
  });

  // PRUEBA 03

  test('Rechazar mensajes vacíos', () {
    expect(
      validateChatText(''),
      isNotNull,
    );

    expect(
      validateChatText('   '),
      isNotNull,
    );
  });

  // PRUEBA 04

  test('Aceptar mensajes válidos', () {
    expect(
      validateChatText('Hola, buenos días.'),
      isNull,
    );

    expect(
      validateChatText(
        '¿Entrenamos mañana?',
      ),
      isNull,
    );
  });

  // PRUEBA 05

  test('Validar longitud máxima del mensaje', () {
    final valid = List.filled(
      500,
      'a',
    ).join();

    final invalid = List.filled(
      501,
      'a',
    ).join();

    expect(
      validateChatText(valid),
      isNull,
    );

    expect(
      validateChatText(invalid),
      isNotNull,
    );
  });

  // PRUEBA 06

  test('El filtro básico reconoce mayúsculas y acentos', () {
    expect(
      containsBasicInsult('IDIOTA'),
      isTrue,
    );

    expect(
      containsBasicInsult('imbécil'),
      isTrue,
    );

    expect(
      containsBasicInsult('Buenos días'),
      isFalse,
    );

    expect(
      containsBasicInsult('Mi rutina personal'),
      isFalse,
    );
  });

  // PRUEBA 07

  test('Identificar mensajes propios y recibidos', () {
    expect(
      received.isMine('my_uid'),
      isFalse,
    );

    expect(
      received.isMine('friend_uid'),
      isTrue,
    );
  });

  // PRUEBA 08

  test('Mostrar indicador de mensaje recibido nuevo', () {
    final preview = ChatPreview(
      friend: friend,
      latest: received,
    );

    expect(
      preview.hasUnread('my_uid'),
      isTrue,
    );
  });

  // PRUEBA 09

  test('Retirar indicador cuando el mensaje se marca como leído', () {
    final preview = ChatPreview(
      friend: friend,
      latest: received,
      lastReadId: received.id,
    );

    expect(
      preview.hasUnread('my_uid'),
      isFalse,
    );
  });

  // PRUEBA 10

  test('Una conversación no disponible no muestra mensajes nuevos', () {
    final preview = ChatPreview(
      friend: friend,
      latest: received,
      available: false,
    );

    expect(
      preview.hasUnread('my_uid'),
      isFalse,
    );
  });
}