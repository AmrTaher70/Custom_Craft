import 'dart:typed_data';

import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/config.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/account/change_password_screen.dart';
import 'package:custom_craft/features/account/contact_screen.dart';
import 'package:custom_craft/features/account/login_screen.dart';
import 'package:custom_craft/models/design_model.dart';
import 'package:custom_craft/services/account_service.dart';
import 'package:custom_craft/services/api_client.dart';
import 'package:custom_craft/services/session.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/widgets/app_background.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/home_navigation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Uint8List? _picture;
  bool _isSigningOut = false;

  @override
  void initState() {
    super.initState();
    if (context.read<Session>().isLoggedIn) _loadPicture();
  }

  Future<void> _loadPicture() async {
    try {
      final picture =
          await context.read<AccountService>().fetchProfilePicture();
      if (mounted) setState(() => _picture = picture);
    } on ApiException catch (error) {
      debugPrint('Could not load the profile picture: $error');
    }
  }

  Future<void> _changePicture() async {
    final account = context.read<AccountService>();
    final file = await ImagePicker()
        .pickImage(source: ImageSource.gallery, maxWidth: 512, maxHeight: 512);
    if (file == null) return;
    final picture = await file.readAsBytes();
    final previous = _picture;
    if (!mounted) return;
    setState(() => _picture = picture);
    try {
      await account.uploadProfilePicture(picture);
    } on ApiException catch (error) {
      debugPrint('$error');
      if (!mounted) return;
      setState(() => _picture = previous);
      showMessage(context, 'Your picture could not be saved.');
    }
  }

  Future<void> _signOut() async {
    if (_isSigningOut) return;
    _isSigningOut = true;
    await context.read<AccountService>().logOut();
    if (!mounted) return;
    context.read<DesignModel>().clear();
    context.read<StudioModel>().clear();
    restartAt(context, const LoginScreen());
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: PageAppBar(
          title: 'Profile',
          leading: IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back, color: AppColors.icon),
            onPressed: () => backToHome(context),
          ),
        ),
        bottomNavigationBar: const HomeNavigationBar(current: HomeTab.profile),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        floatingActionButton: const NewDesignButton(),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                _ProfilePicture(
                  picture: _picture,
                  onChange: session.isLoggedIn ? _changePicture : null,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    session.userName ?? 'Guest',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _MenuItem(
              icon: Icons.brush_outlined,
              label: 'My Designs',
              onTap: () => backToHome(context),
            ),
            if (session.isLoggedIn)
              _MenuItem(
                icon: Icons.key,
                label: 'Change Password',
                onTap: () => openPage(context, const ChangePasswordScreen()),
              ),
            _MenuItem(
              icon: Icons.headset_mic_outlined,
              label: 'Help & Support',
              onTap: () => openPage(context, const ContactScreen()),
            ),
            if (session.isLoggedIn)
              _MenuItem(
                icon: Icons.logout_outlined,
                label: 'Sign out',
                onTap: _signOut,
              )
            else if (!AppConfig.isPreview)
              _MenuItem(
                icon: Icons.login_outlined,
                label: 'Log in or sign up',
                onTap: () => restartAt(context, const LoginScreen()),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProfilePicture extends StatelessWidget {
  const _ProfilePicture({required this.picture, required this.onChange});

  final Uint8List? picture;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final picture = this.picture;
    return SizedBox.square(
      dimension: 72,
      child: Stack(
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: Colors.white,
            backgroundImage: picture == null
                ? const AssetImage(AssetsData.imageProfile)
                : MemoryImage(picture) as ImageProvider,
          ),
          if (onChange != null)
            Align(
              alignment: Alignment.bottomRight,
              child: SizedBox.square(
                dimension: 32,
                child: IconButton.filledTonal(
                  tooltip: 'Change picture',
                  padding: EdgeInsets.zero,
                  iconSize: 20,
                  icon: const Icon(Icons.photo_camera_outlined),
                  onPressed: onChange,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          minVerticalPadding: 20,
          leading: Icon(icon, color: Colors.black),
          title: Text(
            label,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
          ),
          trailing: const Icon(Icons.keyboard_arrow_right_outlined),
          onTap: onTap,
        ),
      ),
    );
  }
}
