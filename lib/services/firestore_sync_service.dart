import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/talentos_repository.dart';
import '../firebase_options.dart';
import 'firestore_rest_client.dart';

class SyncResult {
  final bool sucesso;
  final bool offline;
  final String mensagem;
  final int alunosEnviados;
  final int produtosEnviados;
  final int transacoesEnviadas;
  final int vendasEnviadas;
  final int registrosRecebidos;

  const SyncResult({
    required this.sucesso,
    this.offline = false,
    required this.mensagem,
    this.alunosEnviados = 0,
    this.produtosEnviados = 0,
    this.transacoesEnviadas = 0,
    this.vendasEnviadas = 0,
    this.registrosRecebidos = 0,
  });

  factory SyncResult.offline([String mensagem = 'Sem conexão com a nuvem Firebase ou Firestore inacessível.']) {
    return SyncResult(
      sucesso: false,
      offline: true,
      mensagem: mensagem,
    );
  }

  factory SyncResult.erro(String erro) {
    return SyncResult(
      sucesso: false,
      offline: false,
      mensagem: erro,
    );
  }

  int get totalEnviados =>
      alunosEnviados + produtosEnviados + transacoesEnviadas + vendasEnviadas;
}

class FirestoreSyncService {
  static const String _lastSyncKey = 'firestore_last_sync_time';

  final SharedPreferences _prefs;
  static bool _firebaseIniciado = false;

  FirestoreSyncService(this._prefs);

  static Future<FirestoreSyncService> getInstance() async {
    final prefs = await SharedPreferences.getInstance();
    await _garantirFirebase();
    return FirestoreSyncService(prefs);
  }

  static Future<void> _garantirFirebase() async {
    if (_firebaseIniciado) return;
    try {
      if (Firebase.apps.isEmpty) {
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.linux) {
          // Linux desktop local não tem suporte nativo ao SDK C++ do Firestore
          return;
        }
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      _firebaseIniciado = true;
    } catch (e) {
      debugPrint('Firebase init aviso/erro: $e');
    }
  }

  String? get ultimaSincronizacao => _prefs.getString(_lastSyncKey);

  static bool get isDesktopRest =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.windows);

  bool get isPlataformaSuportada => true;

  FirestoreRestClient _createRestClient() {
    return FirestoreRestClient(
      projectId: DefaultFirebaseOptions.web.projectId,
      apiKey: DefaultFirebaseOptions.web.apiKey,
    );
  }

  /// Testa se a conexão com o Firestore está operacional
  Future<bool> testarConexao() async {
    if (isDesktopRest) {
      final client = _createRestClient();
      try {
        await client.listDocuments('alunos').timeout(const Duration(seconds: 5));
        return true;
      } catch (e) {
        debugPrint('Firestore REST testarConexao: $e');
        return false;
      } finally {
        client.close();
      }
    }

    await _garantirFirebase();
    try {
      final db = FirebaseFirestore.instance;
      await db.collection('alunos').limit(1).get(const GetOptions(source: Source.server)).timeout(
        const Duration(seconds: 5),
      );
      return true;
    } catch (e) {
      debugPrint('Firestore testarConexao: $e');
      return false;
    }
  }

  /// Executa o ciclo de sincronização entre o SQLite Local e o Firestore
  Future<SyncResult> sincronizarTudo(TalentosRepository repo) async {
    if (isDesktopRest) {
      return _sincronizarViaRest(repo);
    }

    await _garantirFirebase();
    if (Firebase.apps.isEmpty) {
      return SyncResult.erro('Firebase não inicializado nesta plataforma.');
    }

    try {
      final db = FirebaseFirestore.instance;

      int alunosEnviados = 0;
      int produtosEnviados = 0;
      int transacoesEnviadas = 0;
      int vendasEnviadas = 0;
      int registrosRecebidos = 0;

      // ------------------------------------------
      // 1. PULL + RECONCILIAÇÃO DE CONFLITOS: Firestore -> SQLite
      // (Executado antes do PUSH para reconciliar saldos/cadastros sem sobrescrever outros dispositivos)
      // ------------------------------------------
      try {
        final alunosSnap = await db.collection('alunos').get();
        final mapAlunos = alunosSnap.docs.map((d) => d.data()).toList();
        registrosRecebidos += await repo.mesclarAlunosRemotos(mapAlunos);
      } catch (e) {
        debugPrint('Erro ao baixar alunos Firestore: $e');
      }

      try {
        final produtosSnap = await db.collection('produtos').get();
        final mapProdutos = produtosSnap.docs.map((d) => d.data()).toList();
        registrosRecebidos += await repo.mesclarProdutosRemotos(mapProdutos);
      } catch (e) {
        debugPrint('Erro ao baixar produtos Firestore: $e');
      }

      // ------------------------------------------
      // 2. PUSH: SQLite (já reconciliado) -> Firestore
      // ------------------------------------------
      final alunosPendentes = await repo.obterAlunosPendentes();
      if (alunosPendentes.isNotEmpty) {
        final batch = db.batch();
        for (final a in alunosPendentes) {
          final uid = a['uid'] as String;
          final map = Map<String, dynamic>.from(a);
          map.remove('synced');
          batch.set(db.collection('alunos').doc(uid), map, SetOptions(merge: true));
        }
        await batch.commit();
        await repo.marcarAlunosSincronizados(alunosPendentes.map((a) => a['uid'] as String).toList());
        alunosEnviados = alunosPendentes.length;
      }

      final produtosPendentes = await repo.obterProdutosPendentes();
      if (produtosPendentes.isNotEmpty) {
        final batch = db.batch();
        for (final p in produtosPendentes) {
          final id = (p['id'] as num).toInt();
          final map = Map<String, dynamic>.from(p);
          map.remove('synced');
          batch.set(db.collection('produtos').doc(id.toString()), map, SetOptions(merge: true));
        }
        await batch.commit();
        await repo.marcarProdutosSincronizados(produtosPendentes.map((p) => (p['id'] as num).toInt()).toList());
        produtosEnviados = produtosPendentes.length;
      }

      final transacoesPendentes = await repo.obterTransacoesPendentes();
      if (transacoesPendentes.isNotEmpty) {
        final batch = db.batch();
        for (final t in transacoesPendentes) {
          final id = t['id'] as String;
          final map = Map<String, dynamic>.from(t);
          map.remove('synced');
          batch.set(db.collection('transacoes_saldo').doc(id), map, SetOptions(merge: true));
        }
        await batch.commit();
        await repo.marcarTransacoesSincronizadas(transacoesPendentes.map((t) => t['id'] as String).toList());
        transacoesEnviadas = transacoesPendentes.length;
      }

      final vendasPendentes = await repo.obterVendasPendentes();
      if (vendasPendentes.isNotEmpty) {
        final batch = db.batch();
        for (final v in vendasPendentes) {
          final id = v['id'] as String;
          final map = Map<String, dynamic>.from(v);
          map.remove('synced');
          final itens = await repo.obterItensVenda(id);
          map['itens'] = itens;
          batch.set(db.collection('vendas').doc(id), map, SetOptions(merge: true));
        }
        await batch.commit();
        await repo.marcarVendasSincronizadas(vendasPendentes.map((v) => v['id'] as String).toList());
        vendasEnviadas = vendasPendentes.length;
      }

      final nowIso = DateTime.now().toIso8601String();
      await _prefs.setString(_lastSyncKey, nowIso);

      return SyncResult(
        sucesso: true,
        offline: false,
        mensagem: 'Sincronização com Firebase concluída com sucesso!',
        alunosEnviados: alunosEnviados,
        produtosEnviados: produtosEnviados,
        transacoesEnviadas: transacoesEnviadas,
        vendasEnviadas: vendasEnviadas,
        registrosRecebidos: registrosRecebidos,
      );
    } catch (e, stack) {
      debugPrint('Erro sincronizar Firestore: $e\n$stack');
      return SyncResult.erro('Falha durante a sincronização com Firebase: $e');
    }
  }

  Future<SyncResult> _sincronizarViaRest(TalentosRepository repo) async {
    final client = _createRestClient();
    try {
      int alunosEnviados = 0;
      int produtosEnviados = 0;
      int transacoesEnviadas = 0;
      int vendasEnviadas = 0;
      int registrosRecebidos = 0;

      // 1. PULL + RECONCILIAÇÃO DE CONFLITOS: Firestore REST -> SQLite
      try {
        final mapAlunos = await client.listDocuments('alunos');
        registrosRecebidos += await repo.mesclarAlunosRemotos(mapAlunos);
      } catch (e) {
        debugPrint('Erro ao baixar alunos Firestore REST: $e');
      }

      try {
        final mapProdutos = await client.listDocuments('produtos');
        registrosRecebidos += await repo.mesclarProdutosRemotos(mapProdutos);
      } catch (e) {
        debugPrint('Erro ao baixar produtos Firestore REST: $e');
      }

      // 2. PUSH: SQLite (já reconciliado) -> Firestore REST
      final alunosPendentes = await repo.obterAlunosPendentes();
      if (alunosPendentes.isNotEmpty) {
        for (final a in alunosPendentes) {
          final uid = a['uid'] as String;
          final map = Map<String, dynamic>.from(a)..remove('synced');
          await client.setDocument('alunos', uid, map);
        }
        await repo.marcarAlunosSincronizados(
          alunosPendentes.map((a) => a['uid'] as String).toList(),
        );
        alunosEnviados = alunosPendentes.length;
      }

      final produtosPendentes = await repo.obterProdutosPendentes();
      if (produtosPendentes.isNotEmpty) {
        for (final p in produtosPendentes) {
          final id = (p['id'] as num).toInt();
          final map = Map<String, dynamic>.from(p)..remove('synced');
          await client.setDocument('produtos', id.toString(), map);
        }
        await repo.marcarProdutosSincronizados(
          produtosPendentes.map((p) => (p['id'] as num).toInt()).toList(),
        );
        produtosEnviados = produtosPendentes.length;
      }

      final transacoesPendentes = await repo.obterTransacoesPendentes();
      if (transacoesPendentes.isNotEmpty) {
        for (final t in transacoesPendentes) {
          final id = t['id'] as String;
          final map = Map<String, dynamic>.from(t)..remove('synced');
          await client.setDocument('transacoes_saldo', id, map);
        }
        await repo.marcarTransacoesSincronizadas(
          transacoesPendentes.map((t) => t['id'] as String).toList(),
        );
        transacoesEnviadas = transacoesPendentes.length;
      }

      final vendasPendentes = await repo.obterVendasPendentes();
      if (vendasPendentes.isNotEmpty) {
        for (final v in vendasPendentes) {
          final id = v['id'] as String;
          final map = Map<String, dynamic>.from(v)..remove('synced');
          map['itens'] = await repo.obterItensVenda(id);
          await client.setDocument('vendas', id, map);
        }
        await repo.marcarVendasSincronizadas(
          vendasPendentes.map((v) => v['id'] as String).toList(),
        );
        vendasEnviadas = vendasPendentes.length;
      }

      final nowIso = DateTime.now().toIso8601String();
      await _prefs.setString(_lastSyncKey, nowIso);

      return SyncResult(
        sucesso: true,
        offline: false,
        mensagem: 'Sincronização Desktop (REST) concluída com sucesso!',
        alunosEnviados: alunosEnviados,
        produtosEnviados: produtosEnviados,
        transacoesEnviadas: transacoesEnviadas,
        vendasEnviadas: vendasEnviadas,
        registrosRecebidos: registrosRecebidos,
      );
    } catch (e, stack) {
      debugPrint('Erro sincronizar Firestore REST: $e\n$stack');
      return SyncResult.erro('Falha na sincronização Desktop (REST): $e');
    } finally {
      client.close();
    }
  }
}

enum AutoSyncStatus { synced, pending, syncing, offline }

/// Controlador leve de sincronização automática em segundo plano:
/// - Sync silencioso ~2s após abrir o app
/// - A cada 60s se houver registros pendentes
/// - A cada 3 min para puxar atualizações de outros dispositivos
/// - Ignora Modo Sandbox e evita execuções concorrentes
class AutoSyncController extends ValueNotifier<AutoSyncStatus> {
  static final AutoSyncController instance = AutoSyncController._();

  AutoSyncController._() : super(AutoSyncStatus.synced);

  Timer? _periodicTimer;
  Timer? _initialTimer;
  bool _running = false;
  int _tickCount = 0;

  void start(TalentosRepository repo) {
    stop();
    _initialTimer = Timer(const Duration(seconds: 2), () {
      unawaited(syncNow(repo, silent: true));
    });

    _periodicTimer = Timer.periodic(const Duration(seconds: 60), (_) async {
      _tickCount++;
      if (repo.isSandboxMode || _running) return;
      try {
        final pendentes = await repo.contarTotalPendentesSincronizacao();
        if (pendentes > 0) {
          value = AutoSyncStatus.pending;
          await syncNow(repo, silent: true);
        } else if (_tickCount % 3 == 0) {
          // A cada 3 minutos faz pull de novidades de outros dispositivos
          await syncNow(repo, silent: true);
        }
      } catch (_) {}
    });
  }

  Future<SyncResult?> syncNow(
    TalentosRepository repo, {
    bool silent = false,
  }) async {
    if (repo.isSandboxMode || _running) return null;

    // Sem chave configurada (ex: dev local sem --dart-define), fica offline silenciosamente
    if (DefaultFirebaseOptions.web.apiKey.isEmpty &&
        DefaultFirebaseOptions.android.apiKey.isEmpty) {
      value = AutoSyncStatus.offline;
      return null;
    }

    _running = true;
    value = AutoSyncStatus.syncing;
    try {
      final service = await FirestoreSyncService.getInstance();
      final result = await service.sincronizarTudo(repo);
      if (result.sucesso) {
        final restantes = await repo.contarTotalPendentesSincronizacao();
        value = restantes > 0 ? AutoSyncStatus.pending : AutoSyncStatus.synced;
      } else {
        value = AutoSyncStatus.offline;
      }
      return result;
    } catch (e) {
      if (!silent) debugPrint('AutoSyncController erro: $e');
      value = AutoSyncStatus.offline;
      return null;
    } finally {
      _running = false;
    }
  }

  void stop() {
    _initialTimer?.cancel();
    _periodicTimer?.cancel();
    _initialTimer = null;
    _periodicTimer = null;
  }
}
