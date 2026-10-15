import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'l10n/app_localizations.dart';

class TimeCapsulePage extends StatefulWidget {
  const TimeCapsulePage({super.key});

  @override
  State<TimeCapsulePage> createState() => _TimeCapsulePageState();
}

class _TimeCapsulePageState extends State<TimeCapsulePage> {
  final _controller = TextEditingController();
  DateTime _unlockDate = DateTime.now().add(const Duration(days: 365)); // Dans 1 an par défaut
  bool _isLoading = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _createCapsule() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      final msg = AppLocalizations.of(context)?.timeCapsuleSignInPrompt ?? 'Veuillez vous connecter pour sceller une capsule.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
      return;
    }

    if (_controller.text.trim().isEmpty) {
      final msg = AppLocalizations.of(context)?.timeCapsuleEmptyMessagePrompt ?? 'Veuillez écrire un message pour votre futur vous.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await FirebaseFirestore.instance.collection('time_capsules').add({
        'userId': user.uid,
        'content': _controller.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'unlockDate': Timestamp.fromDate(_unlockDate),
        'isOpened': false,
      });

      if (mounted) {
        Navigator.pop(context);
        final successMsg = AppLocalizations.of(context)?.timeCapsuleSealedSuccess ?? 'Capsule scellée avec succès !';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$successMsg (${DateFormat('dd MMMM yyyy').format(_unlockDate)})',
            ),
            backgroundColor: Colors.purple,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        final errMsg = AppLocalizations.of(context)?.timeCapsuleSealError ?? 'Erreur lors du scellement :';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$errMsg $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n?.timeCapsuleTitle ?? 'Capsule Temporelle'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      Icons.hourglass_top_rounded,
                      size: 36,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        l10n?.timeCapsuleCardDescription ?? 'Écrivez un message ou un souvenir pour votre futur vous. Il restera secret et scellé jusqu\'à la date choisie.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              l10n?.timeCapsuleMessageLabel ?? 'Votre message au futur',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _controller,
              maxLines: 7,
              decoration: InputDecoration(
                hintText: l10n?.timeCapsuleHint ?? 'Que veux-tu dire à ton futur toi ? Tes espoirs, tes doutes, tes joies...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
            const SizedBox(height: 20),
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                title: Text(l10n?.timeCapsuleOpeningDate ?? 'Date d\'ouverture'),
                subtitle: Text(
                  DateFormat('dd MMMM yyyy').format(_unlockDate),
                  style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: const Icon(Icons.lock_clock),
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _unlockDate,
                    firstDate: DateTime.now().add(const Duration(days: 7)),
                    lastDate: DateTime.now().add(const Duration(days: 365 * 10)),
                  );
                  if (date != null) {
                    setState(() => _unlockDate = date);
                  }
                },
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.lock_outline),
                label: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : Text(l10n?.timeCapsuleSealBtn ?? 'Sceller la Capsule'),
                onPressed: _isLoading ? null : _createCapsule,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
