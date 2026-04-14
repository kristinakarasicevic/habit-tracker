import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloudinary_public/cloudinary_public.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:habit_tracker/pages/tabs/components/habit_log_view.dart';
import 'package:habit_tracker/pages/tabs/components/friend_profile_page.dart';
import 'package:habit_tracker/services/social_service.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

class ProfileTab extends StatefulWidget {
  final String? currentUserId;
  final Future<void> Function(String? userId, bool migrateGuestHabits)
  onAuthChanged;

  const ProfileTab({
    super.key,
    required this.currentUserId,
    required this.onAuthChanged,
  });

  @override
  State<ProfileTab> createState() => ProfileTabState();
}

class ProfileTabState extends State<ProfileTab> {
  final _loginFormKey = GlobalKey<FormState>();
  final _registerFormKey = GlobalKey<FormState>();

  bool _isLoggedIn = false;
  bool _showLogin = true;
  bool _isLoading = false;

  final _loginEmailController = TextEditingController();
  final _loginPasswordController = TextEditingController();
  final _registerNameController = TextEditingController();
  final _registerEmailController = TextEditingController();
  final _registerPasswordController = TextEditingController();
  final _registerConfirmPasswordController = TextEditingController();
  bool _loginPasswordVisible = false;
  bool _registerPasswordVisible = false;
  bool _registerConfirmPasswordVisible = false;

  File? _imageFile; //privremeno cuvanje slike dok se ne posalje u bazu

  //izvace se iz fajla .env kako ne bi bili javno dostupni na gitu
  final cloudinary = CloudinaryPublic(
    dotenv.env['CLOUDINARY_CLOUD_NAME'] ?? '',
    dotenv.env['CLOUDINARY_UPLOAD_PRESET'] ?? '',
    cache: false,
  );

  @override
  void initState() {
    super.initState();
    _isLoggedIn = widget.currentUserId != null;
  }

  @override
  void didUpdateWidget(covariant ProfileTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentUserId != widget.currentUserId) {
      _isLoggedIn = widget.currentUserId != null;
    }
  }

  @override
  void dispose() {
    _loginEmailController.dispose();
    _loginPasswordController.dispose();
    _registerNameController.dispose();
    _registerEmailController.dispose();
    _registerPasswordController.dispose();
    _registerConfirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> login() async {
    if (!(_loginFormKey.currentState?.validate() ?? false)) return;
    setState(() => _isLoading = true);
    try {
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _loginEmailController.text.trim(),
        password: _loginPasswordController.text,
      );
      final uid = credential.user?.uid;
      if (uid == null) throw Exception('Missing user id');
      await widget.onAuthChanged(uid, false);
      if (!mounted) return;
      setState(() => _isLoggedIn = true);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Logged in successfully.')));
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message ?? 'Login failed.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Login failed: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> register() async {
    if (!(_registerFormKey.currentState?.validate() ?? false)) return;
    setState(() => _isLoading = true);
    try {
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: _registerEmailController.text.trim(),
            password: _registerPasswordController.text,
          );
      final uid = credential.user?.uid;
      if (uid == null) throw Exception('Missing user id');
      await credential.user?.updateDisplayName(
        _registerNameController.text.trim(),
      );

      await FirebaseFirestore.instance.collection('Users').doc(uid).set({
        'uid': uid,
        'name': _registerNameController.text.trim(),
        'email': _registerEmailController.text.trim(),
        'role': 'user',
        'friends': <String>[],
      });

      await widget.onAuthChanged(uid, true);
      if (!mounted) return;
      setState(() => _isLoggedIn = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Registration successful. Guest habits transferred.'),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Registration failed.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Registration failed: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> logout() async {
    setState(() => _isLoading = true);
    try {
      await FirebaseAuth.instance.signOut();
      await widget.onAuthChanged(null, false);
      if (!mounted) return;
      setState(() {
        _isLoggedIn = false;
        _showLogin = true;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Logged out.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Logout failed: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm logout'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (shouldLogout == true && mounted) {
      await logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: _isLoggedIn
          ? buildProfileContent(context)
          : buildAuthContent(context),
    );
  }

  Widget buildAuthContent(BuildContext context) {
    return SingleChildScrollView(
      key: const ValueKey('auth_view'),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _showLogin ? 'Login' : 'Register',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _showLogin ? buildLoginForm() : buildRegisterForm(),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _isLoading
                        ? null
                        : () {
                            setState(() => _showLogin = !_showLogin);
                          },
                    child: Text(
                      _showLogin
                          ? "Don't have an account? Register"
                          : 'Already have an account? Login',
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

  Widget buildLoginForm() {
    return Form(
      key: _loginFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _loginEmailController,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (value) {
              if ((value ?? '').trim().isEmpty) return 'Email is required';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _loginPasswordController,
            obscureText: !_loginPasswordVisible,
            decoration:
                const InputDecoration(
                  labelText: 'Password',
                  prefixIcon: Icon(Icons.lock_outline),
                ).copyWith(
                  suffixIcon: IconButton(
                    onPressed: () {
                      setState(
                        () => _loginPasswordVisible = !_loginPasswordVisible,
                      );
                    },
                    icon: Icon(
                      _loginPasswordVisible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
            validator: (value) {
              if ((value ?? '').isEmpty) return 'Password is required';
              return null;
            },
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _isLoading ? null : login,
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Login'),
          ),
        ],
      ),
    );
  }

  Widget buildRegisterForm() {
    return Form(
      key: _registerFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _registerNameController,
            decoration: const InputDecoration(
              labelText: 'Name',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: (value) {
              if ((value ?? '').trim().isEmpty) return 'Name is required';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _registerEmailController,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (value) {
              if ((value ?? '').trim().isEmpty) return 'Email is required';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _registerPasswordController,
            obscureText: !_registerPasswordVisible,
            decoration:
                const InputDecoration(
                  labelText: 'Password',
                  prefixIcon: Icon(Icons.lock_outline),
                ).copyWith(
                  suffixIcon: IconButton(
                    onPressed: () {
                      setState(
                        () => _registerPasswordVisible =
                            !_registerPasswordVisible,
                      );
                    },
                    icon: Icon(
                      _registerPasswordVisible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
            validator: (value) {
              if ((value ?? '').isEmpty) return 'Password is required';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _registerConfirmPasswordController,
            obscureText: !_registerConfirmPasswordVisible,
            decoration:
                const InputDecoration(
                  labelText: 'Confirm Password',
                  prefixIcon: Icon(Icons.lock_person_outlined),
                ).copyWith(
                  suffixIcon: IconButton(
                    onPressed: () {
                      setState(
                        () => _registerConfirmPasswordVisible =
                            !_registerConfirmPasswordVisible,
                      );
                    },
                    icon: Icon(
                      _registerConfirmPasswordVisible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
            validator: (value) {
              if ((value ?? '').isEmpty) return 'Confirm password is required';
              if (value != _registerPasswordController.text) {
                return 'Passwords do not match';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _isLoading ? null : register,
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Register'),
          ),
        ],
      ),
    );
  }

  Widget buildProfileContent(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final displayName = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!
        : 'User';
    final email = user?.email ?? 'No email';
    final currentUserId = widget.currentUserId;

    return ListView(
      key: const ValueKey('profile_view'),
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection('Users')
                .doc(currentUserId)
                .snapshots(),
            builder: (context, snapshot) {
              // default vrednosti dok jos nema podataka
              String? photoUrl;
              if (snapshot.hasData && snapshot.data!.exists) {
                final data = snapshot.data!.data() as Map<String, dynamic>;
                photoUrl = data['profileImageUrl']; // sacuvani link od slike
              }

              return ListTile(
                leading: GestureDetector(
                  onTap: _pickImage, //fja za biranje slike
                  child: CircleAvatar(
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.primaryContainer,
                    backgroundImage: photoUrl != null
                        ? NetworkImage(photoUrl)
                        : null,
                    child: photoUrl == null
                        ? const Icon(Icons.add_a_photo)
                        : null,
                  ),
                ),
                title: Text(displayName),
                subtitle: Text(email),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: buildProfileFriendsSection(context, currentUserId),
        ),
        const SizedBox(height: 12),
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: buildProfileActivitySection(context, currentUserId),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _isLoading ? null : confirmLogout,
          icon: const Icon(Icons.logout),
          label: const Text('Logout'),
        ),
      ],
    );
  }

  Widget buildProfileFriendsSection(
    BuildContext context,
    String? currentUserId,
  ) {
    if (currentUserId == null) {
      return buildProfileCardContent(
        context,
        title: 'Friends',
        child: const Text('Log in to see your friends list.'),
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('Users')
          .doc(currentUserId)
          .snapshots(),
      builder: (context, currentUserSnapshot) {
        if (currentUserSnapshot.hasError) {
          return buildProfileCardContent(
            context,
            title: 'Friends',
            child: const Text('Failed to load friends.'),
          );
        }

        if (!currentUserSnapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final currentUserData =
            currentUserSnapshot.data?.data() ?? <String, dynamic>{};
        final friendIds =
            (currentUserData['friends'] as List<dynamic>? ?? <dynamic>[])
                .map((friend) => friend.toString())
                .toSet();

        if (friendIds.isEmpty) {
          return buildProfileCardContent(
            context,
            title: 'Friends',
            child: const Text('You have not added any friends yet.'),
          );
        }

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('Users').snapshots(),
          builder: (context, usersSnapshot) {
            if (usersSnapshot.hasError) {
              return buildProfileCardContent(
                context,
                title: 'Friends',
                child: const Text('Failed to load friend profiles.'),
              );
            }

            if (!usersSnapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            final friendDocs =
                usersSnapshot.data!.docs
                    .where((doc) => friendIds.contains(doc.id))
                    .toList()
                  ..sort((a, b) {
                    final aName = (a.data()['name'] as String? ?? '').trim();
                    final bName = (b.data()['name'] as String? ?? '').trim();
                    return aName.compareTo(bName);
                  });

            return buildProfileCardContent(
              context,
              title: 'Friends',
              child: friendDocs.isEmpty
                  ? const Text('Your friends could not be loaded.')
                  : Column(
                      children: friendDocs.map((friendDoc) {
                        final friendData = friendDoc.data();
                        final friendName = (friendData['name'] as String? ?? '')
                            .trim();
                        final friendPhotoUrl =
                            friendData['profileImageUrl']
                                as String?; // link slike

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor: Theme.of(
                                context,
                              ).colorScheme.primaryContainer,
                              // ako postoji url, prikaze sliku
                              backgroundImage:
                                  friendPhotoUrl != null &&
                                      friendPhotoUrl.isNotEmpty
                                  ? NetworkImage(friendPhotoUrl)
                                  : null,
                              // ako ne postoji url prikaze inicijale imena
                              child:
                                  (friendPhotoUrl == null ||
                                      friendPhotoUrl.isEmpty)
                                  ? Text(
                                      (friendName.isNotEmpty ? friendName : 'U')
                                          .substring(0, 1)
                                          .toUpperCase(),
                                      style: TextStyle(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onPrimaryContainer,
                                      ),
                                    )
                                  : null,
                            ),
                            title: Text(
                              friendName.isNotEmpty
                                  ? friendName
                                  : 'Unnamed user',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => FriendProfilePage(
                                  currentUserId: currentUserId,
                                  friendUserId: friendDoc.id,
                                  socialService: SocialService(),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
            );
          },
        );
      },
    );
  }

  Widget buildProfileActivitySection(
    BuildContext context,
    String? currentUserId,
  ) {
    if (currentUserId == null) {
      return buildProfileCardContent(
        context,
        title: 'Habit Activity',
        child: const Text('Log in to see your habit statistics.'),
      );
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('Habits').snapshots(),
      builder: (context, habitsSnapshot) {
        if (habitsSnapshot.hasError) {
          return buildProfileCardContent(
            context,
            title: 'Habit Activity',
            child: const Text('Failed to load your habits.'),
          );
        }

        if (!habitsSnapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('HabitLogs')
              .snapshots(),
          builder: (context, logsSnapshot) {
            if (logsSnapshot.hasError) {
              return buildProfileCardContent(
                context,
                title: 'Habit Activity',
                child: const Text('Failed to load your activity.'),
              );
            }

            if (!logsSnapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            final totalHabits = habitsSnapshot.data!.docs
                .where((doc) => doc.data()['userId'] == currentUserId)
                .length;
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final weekStart = today.subtract(const Duration(days: 6));
            var completedToday = 0;
            var weeklyCompleted = 0;

            for (final logDoc in logsSnapshot.data!.docs) {
              final log = HabitLogView.fromMap(logDoc.data());
              if (log.userId != currentUserId || !log.completed) {
                continue;
              }

              final logDay = DateTime(
                log.date.year,
                log.date.month,
                log.date.day,
              );
              if (logDay == today) {
                completedToday++;
              }
              if (!logDay.isBefore(weekStart) && !logDay.isAfter(today)) {
                weeklyCompleted++;
              }
            }

            return buildProfileCardContent(
              context,
              title: 'Habit Activity',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Total habits: $totalHabits'),
                  const SizedBox(height: 6),
                  Text('Completed today: $completedToday'),
                  const SizedBox(height: 6),
                  Text('Completed in the last 7 days: $weeklyCompleted'),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget buildProfileCardContent(
    BuildContext context, {
    required String title,
    required Widget child,
  }) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    // odabir slike iz galerije
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
      });
      //slanje slike prvo na cloudinary a onda taj link na firebase
      _uploadImage();
    }
  }

  //slanje slike prvo na cloudinary a onda taj link na firebase
  Future<void> _uploadImage() async {
    if (_imageFile == null) return;

    try {
      // salje sliku na cloud
      CloudinaryResponse response = await cloudinary.uploadFile(
        CloudinaryFile.fromFile(
          _imageFile!.path,
          resourceType: CloudinaryResourceType.Image,
        ),
      );

      // dobije url slike od clouda
      String downloadUrl = response.secureUrl;

      //cuvanje tog linka u bazi
      await FirebaseFirestore.instance
          .collection('Users')
          .doc(widget.currentUserId)
          .update({'profileImageUrl': downloadUrl});

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile picture updated successfully.')),
      );
    } catch (e) {
      print("Error occurred during upload: $e");
    }
  }
}
