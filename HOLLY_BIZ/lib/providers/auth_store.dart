import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/business_profile.dart';

class AuthStore extends ChangeNotifier {
  AuthStore({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  StreamSubscription<User?>? _authChanges;
  User? user;
  bool isLoading = true;
  bool get isSignedIn => user != null;

  // Business data will be connected when the team modules are integrated.
  final business = const BusinessProfile(
    id: 'preview',
    name: 'HOLLYBIZ Preview',
    currencyCode: 'MYR',
    timeZone: 'Asia/Kuala_Lumpur',
  );

  Future<void> initialize() async {
    _authChanges ??= _auth.authStateChanges().listen((value) {
      user = value;
      isLoading = false;
      notifyListeners();
    });
  }

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signOut() => _auth.signOut();

  @override
  void dispose() {
    _authChanges?.cancel();
    super.dispose();
  }
}
