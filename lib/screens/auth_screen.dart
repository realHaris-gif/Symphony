import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/firebase_service.dart';
import 'home_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with TickerProviderStateMixin {
  bool _isSignUp = false;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  String _selectedGender = 'Male';
  bool _isLoading = false;
  final _firebaseService = FirebaseService();
  late AnimationController _fadeController;
  late AnimationController _slideController;

  // Palette Constants
  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    )..forward();

    _slideController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    )..forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  // Popup Dialog for Errors/Messages
  void _showErrorPopup(String title, String message) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: colorMerino.withOpacity(0.95),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 30,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: colorVeniceBlue.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.info_outline_rounded, color: colorVeniceBlue, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: colorVeniceBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    message,
                    style: TextStyle(
                      fontSize: 14,
                      color: colorVeniceBlue.withOpacity(0.8),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colorVeniceBlue,
                        foregroundColor: colorMerino,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'OK',
                        style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_emailController.text.trim().isEmpty || _passwordController.text.trim().isEmpty) {
      _showErrorPopup('Missing Fields', 'Please fill in all required email and password fields.');
      return;
    }

    if (_isSignUp && (_nameController.text.trim().isEmpty || _ageController.text.trim().isEmpty)) {
      _showErrorPopup('Missing Information', 'Please provide your display name and age to create your account.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      if (_isSignUp) {
        UserCredential credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );

        await credential.user?.updateDisplayName(_nameController.text.trim());

        await _firebaseService.createProfileWithDetails(
          displayName: _nameController.text.trim(),
          age: int.tryParse(_ageController.text.trim()) ?? 20,
          gender: _selectedGender,
        );
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
        await _firebaseService.getCurrentProfile();
      }

      // Fixed: Seamless navigation to home screen upon successful auth avoiding being stuck
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (route) => false,
        );
      }
    } on FirebaseAuthException catch (e) {
      String title = 'Authentication Failed';
      String message = 'Unable to process your request. Please try again.';
      
      if (e.code == 'user-not-found' || e.code == 'invalid-email') {
        title = 'Account Not Found';
        message = 'No account exists with this email address. Please check your spelling or sign up first.';
      } else if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        title = 'Incorrect Password';
        message = 'The password you entered is incorrect. Please double-check and try again.';
      } else if (e.code == 'email-already-in-use') {
        title = 'Email Already Registered';
        message = 'An account already exists with this email address. Try signing in instead.';
      } else if (e.code == 'weak-password') {
        title = 'Weak Password';
        message = 'The password provided is too weak. Please choose a stronger password with at least 6 characters.';
      } else if (e.code == 'network-request-failed') {
        title = 'Connection Error';
        message = 'Network error. Please check your internet connection and try again.';
      }

      if (mounted) {
        _showErrorPopup(title, message);
      }
    } catch (e) {
      if (mounted) {
        _showErrorPopup('Unexpected Error', 'An unexpected error occurred. Please try again later.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Background Image asset (auth_screen.png)
          Container(
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('auth_bg.jpeg'),
                fit: BoxFit.cover,
              ),
            ),
          ),

          // Tinted overlay for readability
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colorVeniceBlue.withOpacity(0.4),
                  colorVeniceBlue.withOpacity(0.7),
                ],
              ),
            ),
          ),

          // Main Content
          SafeArea(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(height: MediaQuery.of(context).size.height * 0.08),

                  // Logo and Branding
                  FadeTransition(
                    opacity: _fadeController,
                    child: Column(
                      children: [
                        const Text(
                          'SYMPHONY',
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            color: colorMerino,
                            letterSpacing: 2.0,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Stay close. Even when you\'re far away.',
                          style: TextStyle(
                            fontSize: 14,
                            color: colorMerino.withOpacity(0.8),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: MediaQuery.of(context).size.height * 0.05),

                  // Glass Auth Card
                  SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.3),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(parent: _slideController, curve: Curves.easeOut),
                    ),
                    child: FadeTransition(
                      opacity: _slideController,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(28),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
                            child: Container(
                              padding: const EdgeInsets.all(32),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(28),
                                color: colorMerino.withOpacity(0.85),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.9),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.15),
                                    blurRadius: 30,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    _isSignUp ? 'Join Symphony' : 'Welcome back',
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      color: colorVeniceBlue,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Your people are only a moment away.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: colorVeniceBlue.withOpacity(0.7),
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                  const SizedBox(height: 28),

                                  // Sign Up Fields
                                  if (_isSignUp) ...[
                                    _buildGlassTextField(
                                      controller: _nameController,
                                      hintText: 'Display Name',
                                      icon: Icons.person,
                                    ),
                                    const SizedBox(height: 14),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _buildGlassTextField(
                                            controller: _ageController,
                                            hintText: 'Age',
                                            icon: Icons.calendar_today,
                                            keyboardType: TextInputType.number,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(16),
                                              color: Colors.white,
                                              border: Border.all(
                                                color: colorRockBlue.withOpacity(0.8),
                                                width: 1.5,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black.withOpacity(0.05),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ],
                                            ),
                                            child: DropdownButtonHideUnderline(
                                              child: DropdownButton<String>(
                                                value: _selectedGender,
                                                dropdownColor: Colors.white,
                                                icon: const Icon(Icons.expand_more, color: colorVeniceBlue),
                                                isExpanded: true,
                                                style: const TextStyle(
                                                  color: colorVeniceBlue,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                                items: ['Male', 'Female', 'Other'].map((g) {
                                                  return DropdownMenuItem(
                                                    value: g,
                                                    child: Text(
                                                      g,
                                                      style: const TextStyle(
                                                        color: colorVeniceBlue,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                  );
                                                }).toList(),
                                                onChanged: (val) => setState(
                                                  () => _selectedGender = val ?? 'Male',
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                  ],

                                  // Email Field
                                  _buildGlassTextField(
                                    controller: _emailController,
                                    hintText: 'Email',
                                    icon: Icons.mail,
                                    keyboardType: TextInputType.emailAddress,
                                  ),
                                  const SizedBox(height: 14),

                                  // Password Field
                                  _buildGlassTextField(
                                    controller: _passwordController,
                                    hintText: 'Password',
                                    icon: Icons.lock,
                                    isPassword: true,
                                  ),
                                  const SizedBox(height: 28),

                                  // Submit Button
                                  _buildGradientButton(),
                                  const SizedBox(height: 16),

                                  // Toggle Sign Up / Sign In
                                  Center(
                                    child: GestureDetector(
                                      onTap: () {
                                        setState(() => _isSignUp = !_isSignUp);
                                        _emailController.clear();
                                        _passwordController.clear();
                                        _nameController.clear();
                                        _ageController.clear();
                                      },
                                      child: RichText(
                                        text: TextSpan(
                                          text: _isSignUp
                                              ? 'Already have an account? '
                                              : 'New to Symphony? ',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: colorVeniceBlue.withOpacity(0.7),
                                          ),
                                          children: [
                                            TextSpan(
                                              text: _isSignUp
                                                  ? 'Sign In'
                                                  : 'Create your account',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                color: colorVeniceBlue,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  SizedBox(height: MediaQuery.of(context).size.height * 0.06),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    bool isPassword = false,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Colors.white,
        border: Border.all(
          color: colorRockBlue.withOpacity(0.8),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: isPassword,
        style: const TextStyle(
          color: colorVeniceBlue,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            color: colorVeniceBlue.withOpacity(0.4),
            fontSize: 14,
            fontWeight: FontWeight.w400,
          ),
          prefixIcon: Icon(
            icon,
            color: colorRockBlue,
            size: 18,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildGradientButton() {
    return GestureDetector(
      onTap: _isLoading ? null : _submit,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colorVeniceBlue,
              colorRockBlue,
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: colorVeniceBlue.withOpacity(0.3),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Center(
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(colorMerino),
                    strokeWidth: 2,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _isSignUp ? 'CREATE ACCOUNT' : 'CONTINUE',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: colorMerino,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.arrow_forward,
                      color: colorMerino,
                      size: 16,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}