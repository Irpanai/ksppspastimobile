import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/services/firebase_notification_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/network/api_client.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';

enum AuthStatus { initial, authenticating, authenticated, unauthenticated, error }

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();

  AuthStatus _status = AuthStatus.initial;
  UserModel? _user;
  String? _token;
  String? _errorMessage;

  AuthStatus get status => _status;
  UserModel? get user => _user;
  String? get token => _token;
  String? get errorMessage => _errorMessage;

  bool get isAuthenticated => _status == AuthStatus.authenticated;
  bool get isLoading => _status == AuthStatus.authenticating;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Check initial auth status on app start (splash / startup)
  Future<void> checkAuthStatus() async {
    final savedToken = await StorageService.getToken();
    if (savedToken == null || savedToken.isEmpty) {
      _status = AuthStatus.unauthenticated;
      _user = null;
      _token = null;
      notifyListeners();
      return;
    }

    _token = savedToken;
    final cachedUser = await StorageService.getUserData();
    if (cachedUser != null) {
      _user = UserModel.fromJson(cachedUser);
      _status = AuthStatus.authenticated;
      notifyListeners();
    }

    // Try to refresh profile from backend /auth/me
    try {
      final userProfile = await _authService.getProfile();
      _user = userProfile;
      _status = AuthStatus.authenticated;
      unawaited(FirebaseNotificationService.instance.syncTokenToServer());
    } on ApiException catch (e) {
      if (e.statusCode == 401 || _user == null) {
        await StorageService.clearAll();
        _token = null;
        _user = null;
        _status = AuthStatus.unauthenticated;
      } else {
        _status = AuthStatus.authenticated;
      }
    } catch (e) {
      // If cached user exists and network failed, keep session authenticated
      if (_user != null) {
        _status = AuthStatus.authenticated;
      } else {
        await StorageService.clearAll();
        _token = null;
        _user = null;
        _status = AuthStatus.unauthenticated;
      }
    }

    notifyListeners();
  }

  /// Login with email and password
  Future<bool> login(String email, String password) async {
    _status = AuthStatus.authenticating;
    _errorMessage = null;
    notifyListeners();

    try {
      final loginData = await _authService.login(email: email.trim(), password: password);
      _token = loginData.token;
      _user = loginData.user;
      _status = AuthStatus.authenticated;
      // Simpan kredensial aman untuk fitur login biometrik
      await StorageService.saveBiometricCredentials(email: email.trim(), password: password);
      unawaited(FirebaseNotificationService.instance.syncTokenToServer());
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Gagal melakukan login: ${e.toString()}';
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    }
  }

  /// Login cepat menggunakan autentikasi biometrik
  Future<bool> loginWithBiometrics() async {
    final credentials = await StorageService.getBiometricCredentials();
    if (credentials != null &&
        credentials['email'] != null &&
        credentials['email']!.isNotEmpty &&
        credentials['password'] != null &&
        credentials['password']!.isNotEmpty) {
      return await login(credentials['email']!, credentials['password']!);
    }

    final savedToken = await StorageService.getToken();
    if (savedToken != null && savedToken.isNotEmpty) {
      _status = AuthStatus.authenticating;
      notifyListeners();
      _token = savedToken;
      try {
        final profile = await _authService.getProfile();
        _user = profile;
        _status = AuthStatus.authenticated;
        notifyListeners();
        return true;
      } catch (_) {
        _status = AuthStatus.unauthenticated;
        notifyListeners();
        return false;
      }
    }
    return false;
  }

  /// Register new member
  Future<bool> register({
    required String name,
    required String email,
    required String password,
    String? passwordConfirmation,
    required String nik,
    required String noHp,
    String? alamat,
    String? tempatLahir,
    String? tanggalLahir,
    String? jenisKelamin,
    String? agama,
    String? pekerjaan,
    String? provinsi,
    String? kabupatenKota,
    String? kecamatan,
    String? kelurahan,
    int? cabangId,
    String? cabang,
    File? fotoWajah,
    File? fotoKtp,
    bool autoAuthenticate = false,
  }) async {
    _status = AuthStatus.authenticating;
    _errorMessage = null;
    notifyListeners();

    try {
      final loginData = await _authService.register(
        name: name.trim(),
        email: email.trim(),
        password: password,
        passwordConfirmation: passwordConfirmation,
        nik: nik.trim(),
        noHp: noHp.trim(),
        alamat: alamat?.trim(),
        tempatLahir: tempatLahir?.trim(),
        tanggalLahir: tanggalLahir?.trim(),
        jenisKelamin: jenisKelamin,
        agama: agama,
        pekerjaan: pekerjaan?.trim(),
        provinsi: provinsi?.trim(),
        kabupatenKota: kabupatenKota?.trim(),
        kecamatan: kecamatan?.trim(),
        kelurahan: kelurahan?.trim(),
        cabangId: cabangId,
        cabang: cabang?.trim(),
        fotoWajah: fotoWajah,
        fotoKtp: fotoKtp,
      );
      _token = loginData.token;
      _user = loginData.user;
      if (autoAuthenticate) {
        _status = AuthStatus.authenticated;
      } else {
        // Tahan transisi AuthWrapper agar halaman registrasi & pop up dialog
        // tidak langsung di-unmount sebelum pengguna menekan tombol "Masuk Beranda".
        _status = AuthStatus.unauthenticated;
      }
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Gagal melakukan registrasi: ${e.toString()}';
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    }
  }

  /// Aktifkan status authenticated setelah user mengonfirmasi pendaftaran
  void setAuthenticated() {
    _status = AuthStatus.authenticated;
    unawaited(FirebaseNotificationService.instance.syncTokenToServer());
    notifyListeners();
  }

  /// Fetch updated profile info from /auth/me
  Future<void> fetchProfile() async {
    try {
      final user = await _authService.getProfile();
      _user = user;
      notifyListeners();
    } catch (_) {
      // Handle silently or update error
    }
  }

  /// Update local user hasPin flag
  void updateHasPin(bool hasPin) {
    if (_user != null) {
      _user = _user!.copyWith(hasPin: hasPin);
      StorageService.saveUserData(_user!.toJson());
      notifyListeners();
    }
  }

  /// Logout and clear state
  Future<void> logout() async {
    await FirebaseNotificationService.instance.removeTokenFromServer();
    try {
      await _authService.logout();
    } catch (_) {}
    _token = null;
    _user = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  /// Request OTP Forgot Password
  Future<Map<String, dynamic>?> requestForgotPasswordOtp(String email) async {
    _errorMessage = null;
    try {
      final res = await _authService.requestForgotPasswordOtp(email);
      return res;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return null;
    } catch (e) {
      _errorMessage = 'Gagal mengirim OTP: ${e.toString()}';
      notifyListeners();
      return null;
    }
  }

  /// Verifikasi OTP
  Future<bool> verifyResetOtp({required String email, required String otp}) async {
    _errorMessage = null;
    try {
      await _authService.verifyResetOtp(email: email, otp: otp);
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Kode OTP tidak valid: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  /// Reset Password with OTP
  Future<bool> resetPasswordWithOtp({
    required String email,
    required String otp,
    required String password,
    required String passwordConfirmation,
  }) async {
    _errorMessage = null;
    try {
      await _authService.resetPasswordWithOtp(
        email: email,
        otp: otp,
        password: password,
        passwordConfirmation: passwordConfirmation,
      );
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Gagal mereset password: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }
}

