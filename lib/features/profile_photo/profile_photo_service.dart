import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show compute, ValueNotifier;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';

import 'profile_photo_models.dart';

// ==================================================
// MOBILEFITNESS PRIVATE PROFILE
// SERVICIO DE FOTOGRAFIAS
// ==================================================

class ProfilePhotoService {
  ProfilePhotoService._();

  static final instance = ProfilePhotoService._();

  final _storage = const FlutterSecureStorage();

  final _picker = ImagePicker();

  final revision = ValueNotifier<int>(0);

  bool _picking = false;

  Future<void> _tail = Future<void>.value();

  // ================================================
  // IDENTIFICADOR DE ALMACENAMIENTO
  // ================================================

  static String keyFor(String uid) {
    return 'mf_profile_photo_v1_$uid';
  }

  // ================================================
  // CONTROL DE SESION
  // ================================================

  void _checkSession(String uid) {
    final user = FirebaseAuth.instance.currentUser;

    if (uid.isEmpty ||
        user == null ||
        user.uid != uid ||
        !user.emailVerified) {
      throw StateError(
        'La sesión no está disponible.',
      );
    }
  }

  // ================================================
  // SERIALIZAR OPERACIONES DE ALMACENAMIENTO
  // ================================================

  Future<T> _queue<T>(
      Future<T> Function() action,
      ) {
    final result = _tail.then(
          (_) => action(),
    );

    _tail = result.then<void>(
          (_) {},
      onError: (Object error, StackTrace stack) {},
    );

    return result;
  }

  // ================================================
  // RECUPERAR FOTOGRAFIA
  // ================================================

  Future<Uint8List?> load(String uid) {
    return _queue(() async {
      _checkSession(uid);

      final raw = await _storage.read(
        key: keyFor(uid),
      );

      _checkSession(uid);

      if (raw == null) {
        return null;
      }

      if (raw.length >
          profilePhotoMaxOutputBytes * 2) {
        throw const FormatException(
          'Fotografía almacenada incorrectamente.',
        );
      }

      final bytes = base64Decode(raw);

      if (!isValidProfilePhoto(bytes)) {
        throw const FormatException(
          'No se pudo recuperar la fotografía.',
        );
      }

      return bytes;
    });
  }

  // ================================================
  // ELEGIR DESDE CAMARA O GALERIA
  // ================================================

  Future<List<Uint8List>?> pick({
    required String uid,
    required ImageSource source,
  }) async {
    _checkSession(uid);

    if (_picking) {
      throw StateError(
        'Ya existe una selección en curso.',
      );
    }

    _picking = true;

    XFile? selected;

    try {
      selected = await _picker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 92,
        preferredCameraDevice: CameraDevice.front,
        requestFullMetadata: false,
      );

      _checkSession(uid);

      if (selected == null) {
        return null;
      }

      final length = await selected.length();

      if (length <= 0 ||
          length > profilePhotoMaxInputBytes) {
        throw const FormatException(
          'La fotografía supera el tamaño permitido.',
        );
      }

      final raw = await selected.readAsBytes();

      _checkSession(uid);

      // Procesar la imagen fuera del hilo principal.

      final prepared = await compute(
        prepareProfilePhotos,
        raw,
      );

      _checkSession(uid);

      return prepared;
    } finally {
      // Las capturas de image_picker se almacenan
      // temporalmente en la caché de la aplicación.
      // No borrar archivos seleccionados de galería.

      final temporary = selected;

      if (source == ImageSource.camera &&
          temporary != null) {
        try {
          await File(temporary.path).delete();
        } catch (_) {
          // La limpieza de caché es de mejor esfuerzo.
        }
      }

      _picking = false;
    }
  }

  // ================================================
  // GUARDAR FOTOGRAFIA DEFINITIVA
  // ================================================

  Future<void> save({
    required String uid,
    required Uint8List bytes,
  }) {
    final copy = Uint8List.fromList(bytes);

    return _queue(() async {
      _checkSession(uid);

      if (!isValidProfilePhoto(copy)) {
        throw const FormatException(
          'La fotografía procesada no es válida.',
        );
      }

      await _storage.write(
        key: keyFor(uid),
        value: base64Encode(copy),
      );

      _checkSession(uid);

      revision.value++;
    });
  }

  // ================================================
  // ELIMINAR FOTOGRAFIA
  // ================================================

  Future<void> delete(String uid) {
    return _queue(() async {
      _checkSession(uid);

      await _storage.delete(
        key: keyFor(uid),
      );

      _checkSession(uid);

      revision.value++;
    });
  }
}