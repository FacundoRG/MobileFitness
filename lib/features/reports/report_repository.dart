import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../organization/private_collection.dart';
import '../outdoor/outdoor_models.dart';

import 'report_models.dart';

// ==================================================
// MOBILEFITNESS INSIGHTS
// REPOSITORIO DE INFORMES
// ==================================================

class ReportRepository {
  final String uid;

  ReportRepository({
    required this.uid,
  }) {
    if (uid.trim().isEmpty) {
      throw ArgumentError(
        'Identificador de usuario incorrecto.',
      );
    }
  }

  FirebaseFirestore get _db =>
      FirebaseFirestore.instance;

  // ================================================
  // PROTEGER LOS DATOS DE LA CUENTA
  // ================================================

  void _checkSession() {
    final user =
        FirebaseAuth.instance.currentUser;

    if (user == null ||
        user.uid != uid ||
        !user.emailVerified) {
      throw StateError(
        'La sesión no está disponible.',
      );
    }
  }

  // ================================================
  // CONSULTA DE AMBOS PERIODOS
  // ================================================

  Query<Map<String, dynamic>> _query(
      ReportPeriod period,
      ) {
    _checkSession();

    return _db
        .collection('users')
        .doc(uid)
        .collection('logs')
        .where(
      'day',
      isGreaterThanOrEqualTo:
      period.previous.firstKey,
    )
        .where(
      'day',
      isLessThanOrEqualTo:
      period.lastKey,
    )
        .orderBy('day');
  }

  // ================================================
  // INTERPRETAR LOS REGISTROS
  // ================================================

  ReportResult _parse(
      QuerySnapshot<Map<String, dynamic>> snapshot,
      ReportPeriod period,
      ) {
    _checkSession();

    final entries = <ReportEntry>[];

    var invalid = 0;

    final supported = ReportKind.values
        .map((kind) => kind.name)
        .toSet();

    for (final document in snapshot.docs) {
      final data = document.data();

      final kind = data['kind'];

      // Estos informes no exportan los registros
      // privados de estado de ánimo o salud.

      if (kind == 'mood' ||
          kind == 'health' ||
          kind == 'reps') {
        continue;
      }

      if (kind is! String ||
          !supported.contains(kind)) {
        invalid++;
        continue;
      }

      try {
        entries.add(
          ReportEntry.fromMap(data),
        );
      } catch (_) {
        invalid++;
      }
    }

    return ReportResult(
      period: period,
      entries: entries,
      fromCache:
      snapshot.metadata.isFromCache,
      pendingWrites:
      snapshot.metadata.hasPendingWrites,
      invalidRecords: invalid,
    );
  }

  // ================================================
  // CONSULTA AUTOMATICA O EXCLUSIVA DE CACHE
  // ================================================

  Stream<ReportResult> watch(
      ReportPeriod period, {
        bool cacheOnly = false,
      }) {
    final query = _query(period);

    final snapshots = cacheOnly
        ? query.get(
      const GetOptions(
        source: Source.cache,
      ),
    ).asStream()
        : query.snapshots(
      includeMetadataChanges: true,
    );

    return snapshots.map(
          (snapshot) => _parse(
        snapshot,
        period,
      ),
    );
  }

  // ================================================
  // SOLICITAR DATOS ACTUALIZADOS
  // ================================================

  Future<ReportResult> fetchServer(
      ReportPeriod period,
      ) async {
    final snapshot = await _query(period)
        .get(
      const GetOptions(
        source: Source.server,
      ),
    )
        .timeout(
      const Duration(seconds: 12),
    );

    return _parse(snapshot, period);
  }

  // ================================================
  // COMPROBAR ESCRITURAS PENDIENTES
  // ================================================

  Future<void> waitForPendingWrites() async {
    _checkSession();

    await _db.waitForPendingWrites().timeout(
      const Duration(seconds: 12),
    );

    _checkSession();
  }

  // ================================================
  // RECORRIDOS OUTDOOR LOCALES
  // ================================================

  Future<List<OutdoorSession>> loadOutdoor() async {
    _checkSession();

    final sessions =
    await PrivateCollectionStore<OutdoorSession>(
      uid: uid,
      namespace: 'outdoor_sessions',
      decode: OutdoorSession.fromMap,
      encode: (session) => session.toMap(),
    ).load();

    _checkSession();

    return sessions;
  }
}