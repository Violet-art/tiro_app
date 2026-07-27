import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import '../services/firestore_services.dart';
import '../widgets/tiro_logo.dart';
import '../utils/category_data.dart';
import 'login_screen.dart';
 
class BotswanaLocations {
  static const List<String> all = [
    'Gaborone',
    'Francistown',
    'Maun',
    'Molepolole',
    'Serowe',
    'Selebi-Phikwe',
    'Lobatse',
    'Mochudi',
    'Palapye',
    'Kasane',
    'Ramotswa',
    'Letlhakane',
    'Sowa Town',
    'Jwaneng',
    'Orapa',
    'Kanye',
    'Mahalapye',
    'Tlokweng',
    'Mogoditshane',
  ];
}
 
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
 
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}
 
class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
 
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  String _selectedRole = 'worker';
 
  // Worker-specific — category picked first, which filters the list of
  // professions offered, which in turn filters the list of skills offered.
  String? _selectedCategory;
  String? _selectedProfession;
  List<String> _selectedSkills = [];

  String? _selectedLocation;
 
  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }
 
  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
 
    if (_selectedRole == 'worker' && _selectedCategory == null) {
      _showError('Please select your service category.');
      return;
    }
    if (_selectedRole == 'worker' && _selectedProfession == null) {
      _showError('Please select your profession.');
      return;
    }
    if (_selectedLocation == null) {
      _showError('Please select your location.');
      return;
    }

    setState(() => _isLoading = true);
 
    try {
      final email = _emailController.text.trim().isEmpty
          ? '${_phoneController.text.trim()}@tiro.app'
          : _emailController.text.trim();
 
      final auth = fb_auth.FirebaseAuth.instance;

      final userCredential = await auth.createUserWithEmailAndPassword(
        email: email,
        password: _passwordController.text,
      );

      final firebaseUser = userCredential.user;
      if (firebaseUser == null) {
        throw Exception('Failed to create user account.');
      }

      await FirestoreService.createOrUpdateUserProfile(
        uid: firebaseUser.uid,
        fullName: _fullNameController.text.trim(),
        email: email,
        phone: _phoneController.text.trim(),
        role: _selectedRole,
        category: _selectedCategory,
        profession: _selectedProfession,
        skills: _selectedSkills,
        location: _selectedLocation,
      );
 
      if (!mounted) return;
 
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const LoginScreen(),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
 
  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
 
  void _showSkillsPicker() {
    final skillOptions = CategoryData.skillsFor(_selectedProfession);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        List<String> tempSelected = List.from(_selectedSkills);
        return StatefulBuilder(
          builder: (ctx, setModalState) => Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Select Your Skills',
                    style: TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                Text(
                    _selectedProfession == null
                        ? 'Choose all that apply'
                        : 'Skills for $_selectedProfession',
                    style: const TextStyle(color: Colors.grey, fontSize: 13)),
                const SizedBox(height: 16),
                Container(
                  height: 350,
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: skillOptions.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: Colors.grey.shade200),
                    itemBuilder: (context, index) {
                      final skill = skillOptions[index];
                      final isSelected = tempSelected.contains(skill);
                      return CheckboxListTile(
                        value: isSelected,
                        onChanged: (val) {
                          setModalState(() {
                            if (val == true) {
                              tempSelected.add(skill);
                            } else {
                              tempSelected.remove(skill);
                            }
                          });
                        },
                        title: Text(skill),
                        activeColor: const Color(0xFF2E7D32),
                        controlAffinity: ListTileControlAffinity.leading,
                        dense: true,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() => _selectedSkills = tempSelected);
                      Navigator.pop(ctx);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Done'),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }
 
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1A2340)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Logo ──────────────────────────────────────────────
                const Center(
                  child: TiroLogo(size: 60),
                ),
                const SizedBox(height: 16),
 
                // ── Header ─────────────────────────────────────────────
                const Text('Create Account',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1A2340))),
                const Text('Join Tiro and start connecting',
                    style: TextStyle(fontSize: 13, color: Colors.grey)),
                const SizedBox(height: 20),
 
                // ── Role Selection ─────────────────────────────────────
                const Text('I am registering as...',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1A2340))),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _RoleCard(
                        label: 'Worker',
                        subtitle: 'Find jobs & earn',
                        icon: Icons.engineering,
                        isSelected: _selectedRole == 'worker',
                        onTap: () => setState(() => _selectedRole = 'worker'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _RoleCard(
                        label: 'Client',
                        subtitle: 'Post jobs & hire',
                        icon: Icons.business_center,
                        isSelected: _selectedRole == 'client',
                        onTap: () => setState(() => _selectedRole = 'client'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
 
                // ── Full Name ──────────────────────────────────────────
                _label(_selectedRole == 'client'
                    ? 'Company / Full Name'
                    : 'Full Name'),
                TextFormField(
                  controller: _fullNameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: _inputDecoration(
                      hint: 'Enter your full name',
                      icon: Icons.person_outline),
                  validator: (v) => v == null || v.isEmpty
                      ? 'Please enter your name'
                      : null,
                ),
                const SizedBox(height: 14),
 
                // ── Phone ──────────────────────────────────────────────
                _label('Phone Number'),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: _inputDecoration(
                      hint: 'e.g. 71234567',
                      icon: Icons.phone_outlined),
                  validator: (v) {
                    if (v == null || v.isEmpty) {
                      return 'Please enter your phone number';
                    }
                    if (v.length < 7) return 'Enter a valid phone number';
                    return null;
                  },
                ),
                const SizedBox(height: 14),
 
                // ── Email (optional) ───────────────────────────────────
                _label('Email Address (optional)'),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: _inputDecoration(
                      hint: 'example@email.com',
                      icon: Icons.email_outlined),
                  validator: (v) {
                    if (v != null &&
                        v.isNotEmpty &&
                        !v.contains('@')) {
                      return 'Enter a valid email address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),

                // ── Location ────────────────────────────────────────────
                _label(_selectedRole == 'worker'
                    ? "Location (where you're based)"
                    : 'Location'),
                DropdownButtonFormField<String>(
                  initialValue: _selectedLocation,
                  decoration: _inputDecoration(
                      hint: 'Select your town/village',
                      icon: Icons.location_on_outlined),
                  isExpanded: true,
                  items: BotswanaLocations.all
                      .map((loc) =>
                          DropdownMenuItem(value: loc, child: Text(loc)))
                      .toList(),
                  onChanged: (v) => setState(() => _selectedLocation = v),
                  validator: (v) =>
                      v == null ? 'Please select your location' : null,
                ),
                const SizedBox(height: 14),

                // ── Worker-specific fields ─────────────────────────────
                if (_selectedRole == 'worker') ...[
                  // Category dropdown — picked first, filters the
                  // profession list below so, e.g., choosing "Beauty &
                  // Cosmetics" only offers professions like Hairdresser
                  // or Makeup Artist rather than every profession in the
                  // app.
                  _label('Service Category'),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedCategory,
                    decoration: _inputDecoration(
                        hint: 'Select a category',
                        icon: Icons.category_outlined),
                    isExpanded: true,
                    icon: const Icon(Icons.keyboard_arrow_down),
                    borderRadius: BorderRadius.circular(14),
                    dropdownColor: Colors.white,
                    elevation: 3,
                    menuMaxHeight: 320,
                    items: CategoryData.categories
                        .map((cat) => DropdownMenuItem(
                              value: cat,
                              child: Text(cat),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() {
                      _selectedCategory = v;
                      // Category changed — the previously chosen
                      // profession/skills may no longer apply, so clear
                      // them rather than silently keeping a mismatched
                      // profession selected.
                      _selectedProfession = null;
                      _selectedSkills = [];
                    }),
                    validator: (v) =>
                        v == null ? 'Please select a category' : null,
                  ),
                  const SizedBox(height: 14),

                  // Profession dropdown — options depend on the category
                  // chosen above.
                  _label('Your Profession'),
                  DropdownButtonFormField<String>(
                    key: ValueKey(_selectedCategory),
                    initialValue: _selectedProfession,
                    decoration: _inputDecoration(
                        hint: _selectedCategory == null
                            ? 'Select a category first'
                            : 'Select your main profession',
                        icon: Icons.work_outline),
                    isExpanded: true,
                    icon: const Icon(Icons.keyboard_arrow_down),
                    borderRadius: BorderRadius.circular(14),
                    dropdownColor: Colors.white,
                    elevation: 3,
                    menuMaxHeight: 320,
                    items: CategoryData.professionsFor(_selectedCategory)
                        .map((cat) => DropdownMenuItem(
                              value: cat,
                              child: Text(cat),
                            ))
                        .toList(),
                    onChanged: _selectedCategory == null
                        ? null
                        : (v) => setState(() {
                              _selectedProfession = v;
                              // Skills picked for the old profession may
                              // not apply to the new one.
                              _selectedSkills = [];
                            }),
                    validator: (v) => v == null
                        ? 'Please select your profession'
                        : null,
                  ),
                  const SizedBox(height: 14),
 
                  // Skills picker
                  _label('Your Skills'),
                  GestureDetector(
                    onTap: _showSkillsPicker,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.handyman_outlined,
                              color: Colors.grey),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _selectedSkills.isEmpty
                                ? const Text('Select your skills',
                                    style: TextStyle(color: Colors.grey))
                                : Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: _selectedSkills
                                        .map((s) => Chip(
                                              label: Text(s,
                                                  style: const TextStyle(
                                                      fontSize: 11)),
                                              backgroundColor:
                                                  const Color(0xFFE8F5E9),
                                              padding: EdgeInsets.zero,
                                              materialTapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ))
                                        .toList(),
                                  ),
                          ),
                          const Icon(Icons.arrow_drop_down,
                              color: Colors.grey),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
 
                // ── Password ───────────────────────────────────────────
                _label('Password'),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: _inputDecoration(
                      hint: 'At least 6 characters',
                      icon: Icons.lock_outline)
                    .copyWith(
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility),
                        onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword),
                      ),
                    ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Enter a password';
                    if (v.length < 6) {
                      return 'Password must be at least 6 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
 
                // ── Confirm Password ───────────────────────────────────
                _label('Confirm Password'),
                TextFormField(
                  controller: _confirmPasswordController,
                  obscureText: _obscureConfirmPassword,
                  decoration: _inputDecoration(
                      hint: 'Re-enter your password',
                      icon: Icons.lock_outline)
                    .copyWith(
                      suffixIcon: IconButton(
                        icon: Icon(_obscureConfirmPassword
                            ? Icons.visibility_off
                            : Icons.visibility),
                        onPressed: () => setState(() =>
                            _obscureConfirmPassword =
                                !_obscureConfirmPassword),
                      ),
                    ),
                  validator: (v) {
                    if (v == null || v.isEmpty) {
                      return 'Please confirm your password';
                    }
                    if (v != _passwordController.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 28),
 
                // ── Register Button ────────────────────────────────────
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _register,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15)),
                    ),
                    child: _isLoading
                        ? const CircularProgressIndicator(
                            color: Colors.white)
                        : const Text('Create Account',
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(height: 16),
 
                // ── Login Link ─────────────────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Already have an account? ',
                        style: TextStyle(color: Colors.grey)),
                    GestureDetector(
                      onTap: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const LoginScreen()),
                      ),
                      child: const Text('Log In',
                          style: TextStyle(
                              color: Color(0xFF2E7D32),
                              fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
 
  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: Color(0xFF1A2340))),
      );
 
  InputDecoration _inputDecoration(
          {required String hint, required IconData icon}) =>
      InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: Colors.grey[100],
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      );
}
 
// ── Role Card ──────────────────────────────────────────────────────────────────
 
class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });
  final String label, subtitle;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;
 
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2E7D32) : Colors.grey[100],
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF2E7D32)
                : Colors.grey.shade300,
          ),
        ),
        child: Column(
          children: [
            Icon(icon,
                color: isSelected ? Colors.white : Colors.grey, size: 28),
            const SizedBox(height: 6),
            Text(label,
                style: TextStyle(
                    color: isSelected ? Colors.white : Colors.grey[700],
                    fontWeight: FontWeight.bold,
                    fontSize: 14)),
            Text(subtitle,
                style: TextStyle(
                    color: isSelected
                        ? Colors.white70
                        : Colors.grey[500],
                    fontSize: 11)),
          ],
        ),
      ),
    );
  }
}