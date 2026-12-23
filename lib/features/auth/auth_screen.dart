import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../filters/filter_provider.dart';
import '../monetization/billing_service.dart';
import '../monetization/paywall_sheet.dart';
import 'auth_service.dart';
import 'preset_sync_service.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _recipeNameCtrl = TextEditingController();
  bool _isSignUp = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _recipeNameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final isPro = ref.watch(isProProvider);
    final presetsAsync = ref.watch(cloudPresetsProvider);

    return Scaffold(
      backgroundColor: LColors.black,
      appBar: AppBar(
        backgroundColor: LColors.black,
        title: Text('Account & Cloud Recipes', style: LText.title.copyWith(fontSize: 18)),
        actions: [
          if (!isPro)
            TextButton(
              onPressed: () => showPaywallSheet(context),
              child: Text('PRO',
                  style: LText.caption.copyWith(color: LColors.yellow)),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (!auth.isSignedIn) ...[
            Glass(
              radius: 22,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _isSignUp ? 'Create LuminaCam Account' : 'Sign In',
                    style: LText.title.copyWith(fontSize: 20),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Sync custom Photographic Styles, LUT intensity & beauty recipes across your devices.',
                    style: LText.caption.copyWith(color: LColors.textDim),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (auth.errorMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(auth.errorMessage!,
                        style: LText.caption.copyWith(color: LColors.red)),
                  ],
                  const SizedBox(height: 14),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: LColors.yellow,
                      foregroundColor: Colors.black,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: auth.isLoading
                        ? null
                        : () {
                            final email = _emailCtrl.text.trim();
                            final pass = _passCtrl.text;
                            if (_isSignUp) {
                              ref
                                  .read(authProvider.notifier)
                                  .signUpWithEmail(email, pass);
                            } else {
                              ref
                                  .read(authProvider.notifier)
                                  .signInWithEmail(email, pass);
                            }
                          },
                    child: auth.isLoading
                        ? const CupertinoActivityIndicator(color: Colors.black)
                        : Text(_isSignUp ? 'Create Account' : 'Sign In',
                            style: LText.body.copyWith(
                                color: Colors.black,
                                fontWeight: FontWeight.w700)),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _isSignUp = !_isSignUp),
                    child: Text(
                      _isSignUp
                          ? 'Already have an account? Sign In'
                          : 'Need an account? Sign Up',
                      style: LText.caption.copyWith(color: LColors.textDim),
                    ),
                  ),
                  const Divider(color: Colors.white12, height: 24),
                  if (Platform.isIOS)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white30),
                        minimumSize: const Size.fromHeight(46),
                      ),
                      onPressed: auth.isLoading
                          ? null
                          : () =>
                              ref.read(authProvider.notifier).signInWithApple(),
                      icon: const Icon(Icons.apple, size: 20),
                      label: const Text('Sign in with Apple'),
                    ),
                  // Automatically hidden on Huawei HMS-only builds!
                  if (!kIsHuaweiFlavor) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white30),
                        minimumSize: const Size.fromHeight(46),
                      ),
                      onPressed: auth.isLoading
                          ? null
                          : () => ref
                              .read(authProvider.notifier)
                              .signInWithGoogle(),
                      icon: const Icon(Icons.g_mobiledata, size: 24),
                      label: const Text('Continue with Google'),
                    ),
                  ],
                ],
              ),
            ),
          ] else ...[
            Glass(
              radius: 20,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: LColors.yellow,
                    child: Icon(CupertinoIcons.person_fill, color: Colors.black),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(auth.displayEmail, style: LText.body),
                        Text(
                          isPro ? 'LuminaCam Pro Active' : 'Free Plan',
                          style: LText.caption.copyWith(
                            color: isPro ? LColors.yellow : LColors.textDim,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref.read(authProvider.notifier).signOut(),
                    child: Text('Sign Out',
                        style: LText.caption.copyWith(color: LColors.red)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Text('Saved Cloud Recipes', style: LText.title.copyWith(fontSize: 18)),
                const Spacer(),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: LColors.yellow,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () async {
                    if (!isPro) {
                      await showPaywallSheet(context,
                          reason: 'Upgrade to Pro to sync custom recipes to the cloud.');
                      return;
                    }
                    await _promptSaveRecipe(context);
                  },
                  icon: Icon(
                      isPro ? CupertinoIcons.cloud_upload : CupertinoIcons.lock_fill,
                      size: 16),
                  label: const Text('Save Current'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            presetsAsync.when(
              loading: () => const Center(child: CupertinoActivityIndicator()),
              error: (e, _) =>
                  Text('Failed to load recipes: $e', style: LText.caption),
              data: (list) {
                if (list.isEmpty) {
                  return Glass(
                    radius: 18,
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'No cloud recipes yet. Dial in a Photographic Style + LUT and tap "Save Current".',
                      style: LText.caption.copyWith(color: LColors.textDim),
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final p in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Glass(
                          radius: 16,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(p.name, style: LText.body),
                                    Text(
                                      'Style: ${p.styleId} • LUT: ${p.lutId} (${(p.lutIntensity * 100).round()}%)',
                                      style: LText.caption
                                          .copyWith(color: LColors.textDim),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  Haptic.medium();
                                  ref
                                      .read(filterProvider.notifier)
                                      .applyCloudRecipe(
                                        styleId: p.styleId,
                                        tone: p.toneValue,
                                        color: p.colorValue,
                                        lutId: p.lutId,
                                        lutIntensity: p.lutIntensity,
                                        beauty: p.beautySettings,
                                      );
                                  Navigator.of(context).pop();
                                },
                                child: Text('Apply',
                                    style: LText.caption
                                        .copyWith(color: LColors.yellow)),
                              ),
                              IconButton(
                                icon: const Icon(CupertinoIcons.trash,
                                    size: 18, color: Colors.white54),
                                onPressed: () async {
                                  await ref
                                      .read(presetSyncServiceProvider)
                                      .deletePreset(p.id);
                                  ref.invalidate(cloudPresetsProvider);
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _promptSaveRecipe(BuildContext context) async {
    _recipeNameCtrl.clear();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141416),
        title: const Text('Save Cloud Recipe'),
        content: TextField(
          controller: _recipeNameCtrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g. Golden Hour Portrait'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(ctx).pop(_recipeNameCtrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    await ref
        .read(presetSyncServiceProvider)
        .saveCurrentRecipe(name, ref.read(filterProvider));
    ref.invalidate(cloudPresetsProvider);
  }
}
