import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'profile_photo_service.dart';

// ==================================================
// AVATAR PRIVADO REUTILIZABLE
// ==================================================

class PrivateProfileAvatar extends StatefulWidget {
  final String uid;

  final double size;

  final Widget fallback;

  const PrivateProfileAvatar({
    super.key,
    required this.uid,
    required this.fallback,
    this.size = 48,
  });

  @override
  State<PrivateProfileAvatar> createState() =>
      _PrivateProfileAvatarState();
}

class _PrivateProfileAvatarState
    extends State<PrivateProfileAvatar> {
  final _auth = FirebaseAuth.instance;

  final _service = ProfilePhotoService.instance;

  late final Stream<User?> _session;

  @override
  void initState() {
    super.initState();

    _session = _auth.userChanges();
  }

  Widget _fallback() {
    return SizedBox(
      width: widget.size,
      height: widget.size,

      child: ClipOval(
        child: widget.fallback,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _session,

      initialData: _auth.currentUser,

      builder: (context, snapshot) {
        final user = snapshot.data;

        final valid =
            !snapshot.hasError &&
                user?.uid == widget.uid &&
                user?.emailVerified == true &&
                _auth.currentUser?.uid == widget.uid &&
                _auth.currentUser?.emailVerified == true;

        if (!valid) {
          return SizedBox(
            width: widget.size,
            height: widget.size,

            child: const Icon(
              Icons.person_outline_rounded,
            ),
          );
        }

        return ValueListenableBuilder<int>(
          valueListenable: _service.revision,

          builder: (context, revision, child) {
            return _ProfilePhotoLoader(
              key: ValueKey(
                '${widget.uid}:$revision',
              ),

              uid: widget.uid,

              size: widget.size,

              fallback: _fallback(),
            );
          },
        );
      },
    );
  }
}

// ==================================================
// CARGADOR DE IMAGEN PRIVADA
// ==================================================

class _ProfilePhotoLoader extends StatefulWidget {
  final String uid;

  final double size;

  final Widget fallback;

  const _ProfilePhotoLoader({
    super.key,
    required this.uid,
    required this.size,
    required this.fallback,
  });

  @override
  State<_ProfilePhotoLoader> createState() =>
      _ProfilePhotoLoaderState();
}

class _ProfilePhotoLoaderState
    extends State<_ProfilePhotoLoader> {
  late final Future<Uint8List?> _future;

  MemoryImage? _provider;

  bool _disposed = false;

  @override
  void initState() {
    super.initState();

    _future = _load();
  }

  Future<Uint8List?> _load() async {
    try {
      final bytes =
      await ProfilePhotoService.instance.load(
        widget.uid,
      );

      if (_disposed ||
          FirebaseAuth.instance.currentUser?.uid !=
              widget.uid ||
          FirebaseAuth.instance.currentUser
              ?.emailVerified !=
              true) {
        return null;
      }

      if (bytes != null) {
        _provider = MemoryImage(bytes);
      }

      return bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _future,

      builder: (context, snapshot) {
        final provider = _provider;

        if (FirebaseAuth.instance.currentUser?.uid !=
            widget.uid ||
            FirebaseAuth.instance.currentUser
                ?.emailVerified !=
                true) {
          return SizedBox(
            width: widget.size,
            height: widget.size,

            child: const Icon(
              Icons.person_outline_rounded,
            ),
          );
        }

        if (snapshot.hasError ||
            snapshot.data == null ||
            provider == null) {
          return widget.fallback;
        }

        return Semantics(
          image: true,
          label: 'Fotografía privada de perfil',

          child: ClipOval(
            child: Image(
              image: provider,

              width: widget.size,
              height: widget.size,

              fit: BoxFit.cover,

              errorBuilder: (
                  context,
                  error,
                  stackTrace,
                  ) {
                return widget.fallback;
              },
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _disposed = true;

    // Retirar la imagen de la caché de Flutter
    // cuando el componente deja de utilizarla.

    _provider?.evict();

    _provider = null;

    super.dispose();
  }
}