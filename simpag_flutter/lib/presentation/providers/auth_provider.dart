import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/auth_repository.dart';
import '../../domain/entities/pengguna_entity.dart';
import 'core_providers.dart';

enum AuthStatus { initializing, unauthenticated, authenticated }

class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.isBusy = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final PenggunaEntity? user;
  final bool isBusy;
  final String? errorMessage;

  AuthState copyWith({
    AuthStatus? status,
    PenggunaEntity? user,
    bool? isBusy,
    String? errorMessage,
    bool clearUser = false,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      isBusy: isBusy ?? this.isBusy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    db: ref.watch(appDatabaseProvider),
    sessionService: ref.watch(secureSessionServiceProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    auth: ref.watch(firebaseAuthProvider),
    firestore: ref.watch(firestoreProvider),
  );
});

class AuthController extends Notifier<AuthState> {
  final ValueNotifier<int> routerRefreshNotifier = ValueNotifier<int>(0);

  @override
  AuthState build() {
    ref.onDispose(routerRefreshNotifier.dispose);
    return const AuthState(status: AuthStatus.initializing);
  }

  void _notifyRouter() {
    routerRefreshNotifier.value++;
  }

  Future<void> initialize() async {
    final repo = ref.read(authRepositoryProvider);
    try {
      final user = await repo.restoreSession();
      if (user != null) {
        await ref.read(syncEngineProvider).initialize(role: user.peran);
        state = AuthState(status: AuthStatus.authenticated, user: user);
      } else {
        state = const AuthState(status: AuthStatus.unauthenticated);
      }
    } catch (_) {
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
    _notifyRouter();
  }

  Future<void> login({
    required String emailOrUsername,
    required String password,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final user = await ref.read(authRepositoryProvider).login(
            emailOrUsername: emailOrUsername,
            password: password,
          );
      await ref.read(syncEngineProvider).initialize(role: user.peran);
      state = AuthState(status: AuthStatus.authenticated, user: user);
      _notifyRouter();
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<int> getPendingQueueCount() {
    return ref.read(authRepositoryProvider).pendingQueueCount();
  }

  Future<void> logout({bool force = false}) async {
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      await ref.read(authRepositoryProvider).logout(force: force);
      ref.read(aiAssistantServiceProvider).resetChat();
      state = const AuthState(status: AuthStatus.unauthenticated);
      _notifyRouter();
    } catch (e) {
      state = state.copyWith(isBusy: false, errorMessage: e.toString());
      rethrow;
    }
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
