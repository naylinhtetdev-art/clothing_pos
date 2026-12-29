import 'package:firebase_auth/firebase_auth.dart';

class UserModel {
  final String uid;
  final String email;
  final String? displayName;
  final String shopName;
  final String shopAddress;
  final String phoneNumber;

  UserModel({
    required this.uid,
    required this.email,
    this.displayName,
    this.shopName = '',
    this.shopAddress = '',
    this.phoneNumber = '',
  });

  factory UserModel.fromFirebase(User user) {
    return UserModel(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName,
    );
  }

  factory UserModel.fromProfile({
    required String uid,
    required String email,
    required Map<String, dynamic> data,
  }) {
    return UserModel(
      uid: uid,
      email: (data['email'] as String?)?.trim().isNotEmpty == true
          ? data['email'] as String
          : email,
      shopName: data['shopName'] as String? ?? '',
      shopAddress: data['address'] as String? ?? '',
      phoneNumber: data['phoneNumber'] as String? ?? '',
    );
  }
}
