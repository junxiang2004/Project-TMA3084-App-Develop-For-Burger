import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/business_profile.dart';
import '../../providers/auth_store.dart';
import '../../shared/common_ui.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});
  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  bool hidePassword = true;
  bool submitting = false;
  String? error;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (submitting || !form.currentState!.validate()) return;
    setState(() {
      submitting = true;
      error = null;
    });
    try {
      await context.read<AuthStore>().signIn(email.text, password.text);
      if (mounted) TextInput.finishAutofillContext();
    } on FirebaseAuthException catch (exception) {
      if (mounted) {
        setState(() {
          error = switch (exception.code) {
            'invalid-email' => 'Enter a valid email address.',
            'invalid-credential' ||
            'wrong-password' ||
            'user-not-found' => 'Email or password is incorrect.',
            'user-disabled' =>
              'This account is disabled. Contact your administrator.',
            'too-many-requests' => 'Too many attempts. Please try again later.',
            'network-request-failed' =>
              'Unable to connect. Check your internet connection.',
            'operation-not-allowed' => 'Email/password sign-in is not enabled. Contact your administrator.',
            _ => 'Sign-in failed. Please try again.',
          };
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Sign-in failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: AutofillGroup(
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Text(
                'HOLLYBIZ',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 32),
              const Text('Sign in', style: TextStyle(fontSize: 20)),
              const SizedBox(height: 24),
              TextFormField(
                controller: email,
                enabled: !submitting,
                decoration: const InputDecoration(labelText: 'Business email'),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                autocorrect: false,
                validator: (value) =>
                    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                        .hasMatch(value?.trim() ?? '')
                    ? null
                    : 'Enter a valid email address.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: password,
                enabled: !submitting,
                obscureText: hidePassword,
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    tooltip: hidePassword ? 'Show password' : 'Hide password',
                    onPressed: submitting
                        ? null
                        : () => setState(() => hidePassword = !hidePassword),
                    icon: Icon(
                      hidePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                autofillHints: const [AutofillHints.password],
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => submit(),
                validator: (value) => value == null || value.isEmpty
                    ? 'Enter your password.'
                    : null,
              ),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: submitting ? null : submit,
                  child: Text(submitting ? 'Signing in...' : 'Sign in'),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

class MorePage extends StatefulWidget {
  const MorePage({super.key});
  @override
  State<MorePage> createState() => _MorePageState();
}

class _MorePageState extends State<MorePage> {
  void openFeature(String route) => Navigator.pushNamed(context, route);
  bool signingOut = false;
  Future<void> signOut() async {
    if (signingOut) return;
    setState(() => signingOut = true);
    try {
      await context.read<AuthStore>().signOut();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not sign out. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const groups = {
      'Business': [
        ('Events', '/events', Icons.event_note_outlined),
        ('Product costing', '/product-costing', Icons.inventory_2_outlined),
        ('Event finances', '/event-finances', Icons.event_outlined),
        (
          'Financial records',
          '/financial-records',
          Icons.account_balance_wallet_outlined,
        ),
      ],
      'Insights': [
        ('Performance', '/performance', Icons.bar_chart_outlined),
        ('Compare events', '/compare-events', Icons.compare_arrows),
        ('AI insights', '/ai-insights', Icons.auto_awesome_outlined),
      ],
      'Account': [('Settings', '/settings', Icons.settings_outlined)],
    };
    return Scaffold(
      appBar: const SecondaryAppBar(title: 'More', showBackButton: false),
      bottomNavigationBar: const MainNavigationBar(selectedIndex: 3),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              context.watch<AuthStore>().business.name,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final group in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                group.key,
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(color: hollyPrimary),
              ),
            ),
            ...group.value.map(
              (link) => ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(link.$3, color: hollyPrimary),
                title: Text(link.$1),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openFeature(link.$2),
              ),
            ),
          ],
          const Divider(),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: signingOut ? null : signOut,
              icon: const Icon(Icons.logout),
              label: Text(signingOut ? 'Signing out...' : 'Sign out'),
            ),
          ),
        ],
      ),
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  BusinessProfile readBusiness() => context.read<AuthStore>().business;
  @override
  Widget build(BuildContext context) {
    final business = readBusiness();
    return Scaffold(
      appBar: const SecondaryAppBar(title: 'Settings'),
      bottomNavigationBar: const MainNavigationBar(selectedIndex: 3),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        children: [
          Text(business.name),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Currency'),
            trailing: Text(business.currencyCode),
          ),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Language'),
            trailing: Text('English'),
          ),
        ],
      ),
    );
  }
}
