import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Get current user
  User? get currentUser => _auth.currentUser;

  // Get email from username
  Future<String?> getEmailFromUsername(String username) async {
    try {
      final doc = await _firestore.collection('usernames').doc(username.toLowerCase()).get();
      if (doc.exists) {
        return doc.data()?['email'] as String?;
      }
      return null;
    } catch (e) {
      print('Error getting email from username: $e');
      return null;
    }
  }

  // Sign up with email and password
  Future<Map<String, dynamic>> signUp({
    required String email,
    required String password,
    required String username,
  }) async {
    try {
      // Create user account
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      User? user = result.user;

      if (user != null) {
        // Update display name with username
        await user.updateDisplayName(username);

        // Save username to email mapping in Firestore
        await _firestore.collection('usernames').doc(username.toLowerCase()).set({
          'email': email,
          'createdAt': FieldValue.serverTimestamp(),
        });

        // Send email verification
        await user.sendEmailVerification();

        return {
          'success': true,
          'message': 'Account created! Please check your email to verify your account.',
          'user': user,
        };
      }

      return {
        'success': false,
        'message': 'Failed to create account',
      };
    } on FirebaseAuthException catch (e) {
      String message = '';
      switch (e.code) {
        case 'weak-password':
          message = 'The password is too weak.';
          break;
        case 'email-already-in-use':
          message = 'An account already exists for this email.';
          break;
        case 'invalid-email':
          message = 'Invalid email address.';
          break;
        case 'network-request-failed':
          message = 'Network error. Please check your internet connection and try again.';
          break;
        default:
          message = 'An error occurred: ${e.message}';
      }
      return {
        'success': false,
        'message': message,
      };
    } catch (e) {
      // Handle network errors
      String errorMessage = e.toString();
      if (errorMessage.contains('network') || errorMessage.contains('timeout')) {
        return {
          'success': false,
          'message': 'Network error. Please check your internet connection and try again.',
        };
      }
      return {
        'success': false,
        'message': 'An unexpected error occurred: $e',
      };
    }
  }

  // Sign in without verification check (for resending verification email)
  Future<void> signInWithoutVerification({
    required String email,
    required String password,
  }) async {
    await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  // Sign in with email and password
  Future<Map<String, dynamic>> signIn({
    required String email,
    required String password,
  }) async {
    try {
      UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      User? user = result.user;

      if (user != null) {
        // Check if email is verified
        if (!user.emailVerified) {
          // Sign out user if email is not verified
          await _auth.signOut();
          return {
            'success': false,
            'message': 'Please verify your email before logging in.',
            'needsVerification': true,
          };
        }

        return {
          'success': true,
          'message': 'Login successful!',
          'user': user,
        };
      }

      return {
        'success': false,
        'message': 'Failed to sign in',
      };
    } on FirebaseAuthException catch (e) {
      String message = '';
      switch (e.code) {
        case 'user-not-found':
          message = 'No account found with this email.';
          break;
        case 'wrong-password':
          message = 'Incorrect password. (Error code: ${e.code})';
          break;
        case 'invalid-email':
          message = 'Invalid email address.';
          break;
        case 'user-disabled':
          message = 'This account has been disabled.';
          break;
        case 'invalid-credential':
          message = 'The email or password is incorrect. Please try again.';
          break;
        default:
          message = 'An error occurred: ${e.message} (Code: ${e.code})';
      }
      return {
        'success': false,
        'message': message,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'An unexpected error occurred: $e',
      };
    }
  }

  // Resend verification email
  Future<Map<String, dynamic>> resendVerificationEmail() async {
    try {
      User? user = _auth.currentUser;
      if (user != null && !user.emailVerified) {
        await user.sendEmailVerification();
        return {
          'success': true,
          'message': 'Verification email sent!',
        };
      }
      return {
        'success': false,
        'message': 'No user found or email already verified.',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to send verification email: $e',
      };
    }
  }

  // Send password reset email
  Future<Map<String, dynamic>> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
      return {
        'success': true,
        'message': 'Password reset email sent! Check your inbox.',
      };
    } on FirebaseAuthException catch (e) {
      String message = '';
      switch (e.code) {
        case 'user-not-found':
          message = 'No account found with this email.';
          break;
        case 'invalid-email':
          message = 'Invalid email address.';
          break;
        default:
          message = 'An error occurred: ${e.message}';
      }
      return {
        'success': false,
        'message': message,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to send password reset email: $e',
      };
    }
  }

  // Sign out
  Future<void> signOut() async {
    await _auth.signOut();
  }
}
