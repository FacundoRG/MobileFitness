import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

typedef CollectionDecoder<T> =
T Function(Map<String, dynamic>);

typedef CollectionEncoder<T> =
Map<String, dynamic> Function(T);

typedef CollectionSave<T> =
Future<bool> Function(List<T>);

typedef CollectionBuilder<T> =
Widget Function(
    BuildContext context,
    List<T> items,
    CollectionSave<T> save,
    );

// ==================================================
// ALMACENAMIENTO PRIVADO REUTILIZABLE
// ==================================================

class PrivateCollectionStore<T> {
  final String uid;
  final String namespace;
  final CollectionDecoder<T> decode;
  final CollectionEncoder<T> encode;

  final _storage =
  const FlutterSecureStorage();

  PrivateCollectionStore({
    required this.uid,
    required this.namespace,
    required this.decode,
    required this.encode,
  });

  static String keyFor(
      String namespace,
      String uid,
      ) {
    return 'mf_${namespace}_v1_$uid';
  }

  String get key => keyFor(namespace, uid);

  void _checkSession() {
    final user =
        FirebaseAuth.instance.currentUser;

    if (user == null ||
        user.uid != uid ||
        !user.emailVerified) {
      throw StateError(
        'La sesión ya no está disponible.',
      );
    }
  }

  Future<List<T>> load() async {
    _checkSession();

    final raw = await _storage.read(
      key: key,
    );

    _checkSession();

    if (raw == null) {
      return <T>[];
    }

    final data = jsonDecode(raw);

    if (data is! Map ||
        data['version'] != 1 ||
        data['items'] is! List) {
      throw const FormatException(
        'Formato de almacenamiento desconocido.',
      );
    }

    return [
      for (final item in data['items'] as List)
        decode(
          Map<String, dynamic>.from(
            item as Map,
          ),
        ),
    ];
  }

  Future<void> save(List<T> items) async {
    _checkSession();

    await _storage.write(
      key: key,
      value: jsonEncode({
        'version': 1,
        'items': items.map(encode).toList(),
      }),
    );

    _checkSession();
  }

  Future<void> delete() async {
    _checkSession();

    await _storage.delete(
      key: key,
    );

    _checkSession();
  }
}

// ==================================================
// PANTALLA CON ALMACENAMIENTO PRIVADO
// ==================================================

class PrivateCollectionPage<T>
    extends StatefulWidget {
  final String title;
  final String namespace;
  final CollectionDecoder<T> decode;
  final CollectionEncoder<T> encode;
  final CollectionBuilder<T> builder;

  final String? legacyLabel;
  final WidgetBuilder? legacyBuilder;

  const PrivateCollectionPage({
    super.key,
    required this.title,
    required this.namespace,
    required this.decode,
    required this.encode,
    required this.builder,
    this.legacyLabel,
    this.legacyBuilder,
  });

  @override
  State<PrivateCollectionPage<T>> createState() =>
      _PrivateCollectionPageState<T>();
}

class _PrivateCollectionPageState<T>
    extends State<PrivateCollectionPage<T>> {
  final _auth = FirebaseAuth.instance;

  late final String? _uid;

  PrivateCollectionStore<T>? _store;

  StreamSubscription<User?>? _subscription;

  List<T> _items = <T>[];

  bool _loading = true;
  bool _saving = false;
  bool _failed = false;
  bool _invalidSession = false;

  bool get _authorized =>
      !_invalidSession &&
          _uid != null &&
          _auth.currentUser?.uid == _uid &&
          _auth.currentUser?.emailVerified == true;

  @override
  void initState() {
    super.initState();

    _uid = _auth.currentUser?.uid;

    final uid = _uid;

    if (uid != null) {
      _store = PrivateCollectionStore<T>(
        uid: uid,
        namespace: widget.namespace,
        decode: widget.decode,
        encode: widget.encode,
      );
    }

    _subscription = _auth
        .userChanges()
        .listen((user) {
      if (!mounted) return;

      if (user?.uid != _uid ||
          user?.emailVerified != true) {
        setState(() {
          _invalidSession = true;
          _items = <T>[];
        });
      }
    });

    unawaited(_load());
  }

  Future<void> _load() async {
    final store = _store;

    if (!_authorized || store == null) {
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
      final items = await store.load();

      if (!mounted || !_authorized) return;

      setState(() {
        _items = items;
      });
    } catch (_) {
      if (mounted && _authorized) {
        setState(() {
          _failed = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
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

  Future<bool> _save(List<T> items) async {
    final store = _store;

    if (!_authorized ||
        _loading ||
        _saving ||
        _failed ||
        store == null) {
      return false;
    }

    setState(() {
      _saving = true;
    });

    try {
      await store.save(items);

      if (!mounted || !_authorized) {
        return false;
      }

      setState(() {
        _items = List<T>.of(items);
      });

      _message('Cambios guardados.');

      return true;
    } catch (_) {
      _message(
        'No se pudieron guardar los cambios.',
      );

      return false;
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _openLegacy() async {
    final builder = widget.legacyBuilder;

    if (!_authorized ||
        _saving ||
        builder == null) {
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: builder,
      ),
    );
  }

  Widget _notice({
    required IconData icon,
    required String title,
    required String description,
    Widget? action,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 48,
              color: Theme.of(context)
                  .colorScheme
                  .primary,
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge,
            ),
            const SizedBox(height: 10),
            Text(
              description,
              textAlign: TextAlign.center,
            ),
            if (action != null) ...[
              const SizedBox(height: 18),
              action,
            ],
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (!_authorized) {
      return _notice(
        icon: Icons.lock_outline_rounded,
        title: 'Sesión no disponible',
        description:
        'Inicia sesión con una cuenta verificada.',
      );
    }

    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_failed) {
      return _notice(
        icon: Icons.error_outline_rounded,
        title: 'No se pudieron cargar tus datos',
        description:
        'La información existente no se '
            'sobrescribirá.',
        action: FilledButton.icon(
          onPressed: _load,
          icon: const Icon(
            Icons.refresh_rounded,
          ),
          label: const Text('Reintentar'),
        ),
      );
    }

    return Column(
      children: [
        if (_saving)
          const LinearProgressIndicator(
            minHeight: 3,
          ),

        if (widget.legacyLabel != null &&
            widget.legacyBuilder != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              12, 0, 12, 4,
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _saving
                    ? null
                    : _openLegacy,
                icon: const Icon(
                  Icons.history_rounded,
                  size: 18,
                ),
                label: Text(
                  widget.legacyLabel!,
                ),
              ),
            ),
          ),

        Expanded(
          child: AbsorbPointer(
            absorbing: _saving,
            child: widget.builder(
              context,
              List<T>.unmodifiable(_items),
              _save,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
        ),
        body: SafeArea(
          top: false,
          child: _body(),
        ),
      ),
    );
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());

    _items = <T>[];

    super.dispose();
  }
}