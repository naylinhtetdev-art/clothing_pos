import 'package:cloud_firestore/cloud_firestore.dart';

class ProfileService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Create Profile
  Future<void> createProfile({
    required String uid,
    required String shopName,
    required String phoneNumber,
    required String address,
    required String email,
  }) async {
    await _firestore.collection('users').doc(uid).set({
      'uid': uid,
      'shopName': shopName,
      'phoneNumber': phoneNumber,
      'address': address,
      'email': email,
      'isActive': true,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Get Profile
  Future<DocumentSnapshot<Map<String, dynamic>>> getProfile(String uid) async {
    return await _firestore.collection('users').doc(uid).get();
  }

  // Profile Stream
  Stream<DocumentSnapshot<Map<String, dynamic>>> profileStream(String uid) {
    return _firestore.collection('users').doc(uid).snapshots();
  }

  // Update Profile
  Future<void> updateProfile({
    required String uid,
    required String shopName,
    required String phoneNumber,
    required String address,
  }) async {
    await _firestore.collection('users').doc(uid).update({
      'shopName': shopName,
      'phoneNumber': phoneNumber,
      'address': address,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
