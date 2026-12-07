import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';

import '../settings/personalize_screen.dart';

import 'profile_photo_models.dart';
import 'profile_photo_service.dart';
import 'private_profile_avatar.dart';

// ==================================================
// MOBILEFITNESS PROFILE
// PANTALLA DE FOTOGRAFIA PRIVADA
// ==================================================

class ProfilePhotoScreen extends StatefulWidget {
  const ProfilePhotoScreen({super.key});

  @override
  State<ProfilePhotoScreen> createState() =>
      _ProfilePhotoScreenState();
}

class _ProfilePhotoScreenState
    extends State<ProfilePhotoScreen> {
  final _auth = FirebaseAuth.instance;

  final _service = ProfilePhotoService.instance;

  late final String? _uid;

  late final Stream<User?> _session;

  bool _hasPhoto = false;
  bool _loading = true;
  bool _busy = false;
  bool _failed = false;

  bool get _authorized =>
      _uid != null &&
          _auth.currentUser?.uid == _uid &&
          _auth.currentUser?.emailVerified == true;

  Color get _accent =>
      Theme.of(context).brightness ==
          Brightness.dark
          ? const Color(0xFFC4B1FF)
          : const Color(0xFF7955D9);

  Color get _muted =>
      Theme.of(context).colorScheme.onSurfaceVariant;

  @override
  void initState() {
    super.initState();

    _uid = _auth.currentUser?.uid;

    _session = _auth.userChanges();

    _load();
  }

  // ================================================
  // RECUPERAR ESTADO DE FOTOGRAFIA
  // ================================================

  Future<void> _load() async {
    final uid = _uid;

    if (!_authorized || uid == null) {
      if (mounted) {
        setState(() => _loading = false);
      }

      return;
    }

    setState(() {
      _loading = true;
      _failed = false;
    });

    try {
      final bytes = await _service.load(uid);

      if (!mounted || !_authorized) return;

      setState(() {
        _hasPhoto = bytes != null;
      });
    } catch (_) {
      if (mounted && _authorized) {
        setState(() {
          _failed = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _message(String message) {
    if (!mounted || !_authorized) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  // ================================================
  // SELECCIONAR Y GUARDAR FOTOGRAFIA
  // ================================================

  Future<void> _choose(ImageSource source) async {
    final uid = _uid;

    if (!_authorized ||
        uid == null ||
        _busy ||
        _loading ||
        _failed) {
      return;
    }

    setState(() => _busy = true);

    try {
      final options = await _service.pick(
        uid: uid,
        source: source,
      );

      if (!mounted ||
          !_authorized ||
          options == null) {
        return;
      }

      final selected = await showDialog<Uint8List>(
        context: context,

        builder: (_) => _PhotoCropDialog(
          uid: uid,
          options: options,
        ),
      );

      if (!mounted ||
          !_authorized ||
          selected == null) {
        return;
      }

      await _service.save(
        uid: uid,
        bytes: selected,
      );

      if (!mounted || !_authorized) return;

      setState(() {
        _hasPhoto = true;
      });

      _message(
        'Fotografía de perfil guardada.',
      );
    } on FormatException catch (error) {
      _message(error.message);
    } catch (_) {
      _message(
        'No se pudo preparar la fotografía. '
            'Comprueba los permisos e inténtalo de nuevo.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ================================================
  // ELIMINAR FOTOGRAFIA
  // ================================================

  Future<void> _delete() async {
    final uid = _uid;

    if (!_authorized ||
        uid == null ||
        _busy ||
        (!_hasPhoto && !_failed)) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Eliminar fotografía',
        ),

        content: const Text(
          'Se eliminará la copia privada '
              'guardada en MobileFitness.\n\n'
              'Tu imagen original de la galería '
              'no será eliminada.',
        ),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              false,
            ),

            child: const Text('Cancelar'),
          ),

          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              true,
            ),

            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (!mounted ||
        !_authorized ||
        confirmed != true ||
        _busy) {
      return;
    }

    setState(() => _busy = true);

    try {
      await _service.delete(uid);

      if (!mounted || !_authorized) return;

      setState(() {
        _hasPhoto = false;
        _failed = false;
      });

      _message(
        'Fotografía eliminada.',
      );
    } catch (_) {
      _message(
        'No se pudo eliminar la fotografía.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ================================================
  // AVATARES ANTERIORES
  // ================================================

  Future<void> _openAvatars() async {
    if (!_authorized || _busy) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const PersonalizeScreen(),
      ),
    );
  }

  // ================================================
  // ENCABEZADO DE PERFIL
  // ================================================

  Widget _hero() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(22),

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),

        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,

          colors: [
            Color(0xFF9274E8),
            Color(0xFF5141AE),
          ],
        ),
      ),

      child: Column(
        children: [
          const Text(
            'MOBILEFITNESS PROFILE',

            style: TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
              fontSize: 10,
            ),
          ),

          const SizedBox(height: 20),

          Stack(
            alignment: Alignment.bottomRight,

            children: [
              Container(
                padding: const EdgeInsets.all(5),

                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),

                child: PrivateProfileAvatar(
                  uid: _uid!,

                  size: 118,

                  fallback: const CircleAvatar(
                    backgroundColor: Color(0xFFE7DDFB),

                    child: Icon(
                      Icons.person_rounded,
                      size: 65,
                      color: Color(0xFF7955D9),
                    ),
                  ),
                ),
              ),

              Material(
                color: const Color(0xFF7955D9),
                shape: const CircleBorder(),

                child: IconButton(
                  tooltip: 'Cambiar fotografía',

                  onPressed: _busy
                      ? null
                      : () => _choose(
                    ImageSource.gallery,
                  ),

                  icon: const Icon(
                    Icons.camera_alt_rounded,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          const Text(
            'Mi identidad',

            textAlign: TextAlign.center,

            style: TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            _hasPhoto
                ? 'Tu fotografía personal'
                : 'Personaliza tu espacio',

            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
            ),
          ),

          const SizedBox(height: 14),

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 9,
            ),

            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.16,
              ),

              borderRadius: BorderRadius.circular(18),
            ),

            child: const Row(
              mainAxisSize: MainAxisSize.min,

              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 16,
                  color: Colors.white,
                ),

                SizedBox(width: 7),

                Text(
                  'Perfil privado',

                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // COMPONENTE DE OPCIONES
  // ================================================

  Widget _option({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback? onTap,
    Color? color,
  }) {
    final accent = color ?? _accent;

    return Card(
      margin: const EdgeInsets.only(
        bottom: 10,
      ),

      child: ListTile(
        contentPadding: const EdgeInsets.all(13),

        leading: Container(
          width: 46,
          height: 46,

          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),

          child: Icon(
            icon,
            color: accent,
            size: 25,
          ),
        ),

        title: Text(
          title,

          style: const TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),

        subtitle: Text(subtitle),

        trailing: const Icon(
          Icons.chevron_right_rounded,
        ),

        onTap: onTap,
      ),
    );
  }

  // ================================================
  // CONTENIDO PRINCIPAL
  // ================================================

  Widget _content() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_failed) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),

          child: Column(
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: _accent,
                size: 48,
              ),

              const SizedBox(height: 15),

              const Text(
                'No se pudo recuperar la fotografía.',
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 10),

              FilledButton(
                onPressed: _busy ? null : _load,

                child: const Text('Reintentar'),
              ),

              TextButton(
                onPressed: _busy ? null : _delete,

                child: const Text(
                  'Eliminar copia dañada',
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        if (_busy)
          LinearProgressIndicator(
            minHeight: 3,
            color: _accent,
          ),

        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),

            children: [
              _hero(),

              const SizedBox(height: 23),

              const Text(
                'Personalizar fotografía',

                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(height: 14),

              _option(
                title: 'Tomar fotografía',

                subtitle:
                'Utiliza la cámara del dispositivo.',

                icon: Icons.camera_alt_outlined,

                onTap: _busy
                    ? null
                    : () => _choose(
                  ImageSource.camera,
                ),
              ),

              _option(
                title: 'Elegir desde galería',

                subtitle:
                'Selecciona y recorta una imagen.',

                icon: Icons.photo_library_outlined,

                onTap: _busy
                    ? null
                    : () => _choose(
                  ImageSource.gallery,
                ),
              ),

              _option(
                title: 'Mis avatares',

                subtitle:
                'Accede a la personalización anterior.',

                icon: Icons.face_rounded,

                onTap: _busy
                    ? null
                    : _openAvatars,
              ),

              _option(
                title: 'Eliminar fotografía',

                subtitle: _hasPhoto
                    ? 'Volver al avatar predeterminado.'
                    : 'Todavía no tienes una fotografía.',

                icon: Icons.delete_outline_rounded,

                color: Theme.of(context)
                    .colorScheme
                    .error,

                onTap: _busy || !_hasPhoto
                    ? null
                    : _delete,
              ),

              const SizedBox(height: 18),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(17),

                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,

                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            color: _accent,
                            size: 30,
                          ),

                          const SizedBox(width: 12),

                          const Expanded(
                            child: Text(
                              'Tu fotografía es privada',

                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 13),

                      Text(
                        'La copia procesada se guarda '
                            'de forma cifrada en este dispositivo.\n\n'
                            'No se publica en el chat, '
                            'la comunidad ni Cloudinary.\n\n'
                            'No se sincroniza entre teléfonos. '
                            'Si eliminas los datos de la aplicación, '
                            'podrías perder esta fotografía.',

                        style: TextStyle(
                          color: _muted,
                          height: 1.5,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _session,

      initialData: _auth.currentUser,

      builder: (context, snapshot) {
        final valid =
            !snapshot.hasError &&
                snapshot.data?.uid == _uid &&
                snapshot.data?.emailVerified == true &&
                _authorized;

        return PopScope(
          canPop: !_busy,

          child: Scaffold(
            appBar: AppBar(
              title: const Text(
                'Fotografía de perfil',
              ),
            ),

            body: SafeArea(
              top: false,

              child: valid
                  ? _content()
                  : const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),

                  child: Text(
                    'Inicia sesión con una cuenta '
                        'verificada para continuar.',

                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ==================================================
// DIALOGO DE RECORTE Y VISTA PREVIA
// ==================================================

class _PhotoCropDialog extends StatefulWidget {
  final String uid;

  final List<Uint8List> options;

  const _PhotoCropDialog({
    required this.uid,
    required this.options,
  });

  @override
  State<_PhotoCropDialog> createState() =>
      _PhotoCropDialogState();
}

class _PhotoCropDialogState
    extends State<_PhotoCropDialog> {
  ProfilePhotoCrop _selected = ProfilePhotoCrop.center;

  late final Stream<User?> _session;

  late final List<MemoryImage> _providers;

  @override
  void initState() {
    super.initState();

    _session = FirebaseAuth.instance.userChanges();

    _providers = [
      for (final bytes in widget.options)
        MemoryImage(bytes),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _session,

      initialData: FirebaseAuth.instance.currentUser,

      builder: (context, snapshot) {
        final valid =
            !snapshot.hasError &&
                snapshot.data?.uid == widget.uid &&
                snapshot.data?.emailVerified == true &&
                FirebaseAuth.instance.currentUser?.uid ==
                    widget.uid &&
                FirebaseAuth.instance.currentUser
                    ?.emailVerified ==
                    true;

        if (!valid) {
          return AlertDialog(
            title: const Text('Sesión no disponible'),

            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cerrar'),
              ),
            ],
          );
        }

        return AlertDialog(
          title: const Text(
            'Ajustar fotografía',
          ),

          scrollable: true,

          content: Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              const Text(
                'Selecciona el encuadre que prefieras.',
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 18),

              ClipOval(
                child: Image(
                  image: _providers[_selected.index],

                  width: 190,
                  height: 190,

                  fit: BoxFit.cover,
                ),
              ),

              const SizedBox(height: 18),

              Wrap(
                alignment: WrapAlignment.center,
                spacing: 7,
                runSpacing: 7,

                children: [
                  for (final crop
                  in ProfilePhotoCrop.values)
                    ChoiceChip(
                      label: Text(crop.label),

                      selected: _selected == crop,

                      onSelected: (_) {
                        setState(() {
                          _selected = crop;
                        });
                      },
                    ),
                ],
              ),

              const SizedBox(height: 13),

              Text(
                '$profilePhotoSize x '
                    '$profilePhotoSize píxeles · JPEG',

                style: Theme.of(context)
                    .textTheme
                    .bodySmall,
              ),
            ],
          ),

          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(context),

              child: const Text('Cancelar'),
            ),

            FilledButton(
              onPressed: () {
                if (FirebaseAuth.instance
                    .currentUser
                    ?.uid !=
                    widget.uid ||
                    FirebaseAuth.instance
                        .currentUser
                        ?.emailVerified !=
                        true) {
                  Navigator.pop(context);
                  return;
                }

                Navigator.pop(
                  context,
                  widget.options[_selected.index],
                );
              },

              child: const Text('Guardar'),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    for (final provider in _providers) {
      provider.evict();
    }

    super.dispose();
  }
}