import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/supabase_config.dart';

class SupabaseService {
    // Send password reset OTP to email
    static Future<void> sendPasswordResetOtp(String email) async {
      try {
        await _client.auth.resetPasswordForEmail(email);
      } catch (e) {
        throw Exception('Failed to send OTP: $e');
      }
    }

    // Verify OTP and reset password
    static Future<void> verifyOtpAndResetPassword({
      required String email,
      required String otp,
      required String newPassword,
    }) async {
      try {
        await _client.auth.verifyOTP(
          type: OtpType.recovery,
          token: otp,
          email: email,
        );
        await _client.auth.updateUser(
          UserAttributes(password: newPassword),
        );
      } catch (e) {
        throw Exception('Failed to reset password: $e');
      }
    }
  static final SupabaseClient _client = SupabaseConfig.client;

  // Example: Get data from a table
  static Future<List<Map<String, dynamic>>> getTableData(String tableName) async {
    try {
      final response = await _client.from(tableName).select();
      return response;
    } catch (e) {
      throw Exception('Error fetching data: $e');
    }
  }

  // Example: Insert data into a table
  static Future<void> insertData(String tableName, Map<String, dynamic> data) async {
    try {
      await _client.from(tableName).insert(data);
    } catch (e) {
      throw Exception('Error inserting data: $e');
    }
  }

  // Example: Update data in a table
  static Future<void> updateData(
    String tableName,
    int id,
    Map<String, dynamic> data,
  ) async {
    try {
      await _client.from(tableName).update(data).eq('id', id);
    } catch (e) {
      throw Exception('Error updating data: $e');
    }
  }

  // Example: Delete data from a table
  static Future<void> deleteData(String tableName, int id) async {
    try {
      await _client.from(tableName).delete().eq('id', id);
    } catch (e) {
      throw Exception('Error deleting data: $e');
    }
  }

  // Example: Authentication - Sign up
  static Future<AuthResponse> signUp(String email, String password) async {
    try {
      final response = await _client.auth.signUp(email: email, password: password);
      return response;
    } catch (e) {
      throw Exception('Error signing up: $e');
    }
  }

  // Example: Authentication - Sign in
  static Future<AuthResponse> signIn(String email, String password) async {
    try {
      final response = await _client.auth.signInWithPassword(email: email, password: password);
      return response;
    } catch (e) {
      throw Exception('Error signing in: $e');
    }
  }

  // Example: Get current user
  static User? getCurrentUser() {
    return _client.auth.currentUser;
  }

  // Example: Sign out
  static Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (e) {
      throw Exception('Error signing out: $e');
    }
  }
}
