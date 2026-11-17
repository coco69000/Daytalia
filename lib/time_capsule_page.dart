// File: time_capsule_page.dart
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
  final User? _user = FirebaseAuth.instance.currentUser;

  // Boîte de dialogue pour créer et sceller une nouvelle capsule
  void _showCreateCapsuleDialog() {
    final controller = TextEditingController();
    DateTime unlockDate = DateTime.now().add(const Duration(days: 365));
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final l10n = AppLocalizations.of(context);

          return Container(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade400,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.hourglass_top_rounded, color: Colors.purple, size: 28),
                      const SizedBox(width: 10),
                      Text(
                        l10n?.timeCapsuleTitle ?? 'Sceller une Capsule',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n?.timeCapsuleCardDescription ??
                        'Écrivez un message pour votre futur vous. Il restera secret et scellé jusqu\'à la date choisie.',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: controller,
                    maxLines: 5,
                    decoration: InputDecoration(
                      hintText: l10n?.timeCapsuleHint ??
                          'Que veux-tu dire à ton futur toi ? Tes espoirs, tes doutes...',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    child: ListTile(
                      leading: const Icon(Icons.lock_clock, color: Colors.purple),
                      title: Text(l10n?.timeCapsuleOpeningDate ?? 'Date d\'ouverture'),
                      subtitle: Text(
                        DateFormat('dd MMMM yyyy').format(unlockDate),
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.purple),
                      ),
                      trailing: const Icon(Icons.edit_calendar),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: unlockDate,
                          firstDate: DateTime.now().add(const Duration(days: 7)),
                          lastDate: DateTime.now().add(const Duration(days: 365 * 10)),
                        );
                        if (picked != null) {
                          setModalState(() => unlockDate = picked);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.purple,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Icon(Icons.lock_outline),
                      label: Text(l10n?.timeCapsuleSealBtn ?? 'Sceller la Capsule'),
                      onPressed: isSaving
                          ? null
                          : () async {
                              final text = controller.text.trim();
                              if (text.isEmpty) return;

                              final messenger = ScaffoldMessenger.of(context);
                              setModalState(() => isSaving = true);
                              try {
                                await FirebaseFirestore.instance.collection('time_capsules').add({
                                  'userId': _user!.uid,
                                  'content': text,
                                  'createdAt': FieldValue.serverTimestamp(),
                                  'unlockDate': Timestamp.fromDate(unlockDate),
                                  'isOpened': false,
                                  'notified': false,
                                });
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (mounted) {
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Capsule scellée jusqu\'au ${DateFormat('dd MMMM yyyy').format(unlockDate)} !',
                                      ),
                                      backgroundColor: Colors.purple,
                                    ),
                                  );
                                }
                              } catch (e) {
                                setModalState(() => isSaving = false);
                              }
                            },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // Boîte de dialogue pour lire une capsule prête ou déjà ouverte
  void _openCapsule(DocumentSnapshot doc) async {
    final data = doc.data() as Map<String, dynamic>;
    final bool isOpened = data['isOpened'] == true;
    final content = data['content'] as String? ?? '';
    final unlockDate = (data['unlockDate'] as Timestamp).toDate();
    final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

    // Marquer comme ouverte dans Firestore lors de la première ouverture
    if (!isOpened) {
      await doc.reference.update({'isOpened': true});
    }

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: const [
            Icon(Icons.mark_email_read_outlined, color: Colors.purple, size: 28),
            SizedBox(width: 10),
            Text('Message du passé'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (createdAt != null)
                Text(
                  'Écrit le ${DateFormat('dd MMMM yyyy').format(createdAt)} • Prévue pour le ${DateFormat('dd MMMM yyyy').format(unlockDate)}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey, fontStyle: FontStyle.italic),
                ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.purple.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.purple.withValues(alpha: 0.2)),
                ),
                child: Text(
                  content,
                  style: const TextStyle(fontSize: 15, height: 1.5),
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            tooltip: 'Supprimer',
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: ctx,
                builder: (confirmCtx) => AlertDialog(
                  title: const Text('Supprimer la capsule ?'),
                  content: const Text('Cette action est irréversible.'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(confirmCtx, false),
                      child: const Text('Annuler'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(confirmCtx, true),
                      style: TextButton.styleFrom(foregroundColor: Colors.red),
                      child: const Text('Supprimer'),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                if (ctx.mounted) Navigator.pop(ctx);
                await doc.reference.delete();
              }
            },
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.purple, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    if (_user == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n?.timeCapsuleTitle ?? 'Capsule Temporelle')),
        body: const Center(child: Text('Veuillez vous connecter pour voir vos capsules.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n?.timeCapsuleTitle ?? 'Capsule Temporelle'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.purple,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Sceller une capsule'),
        onPressed: _showCreateCapsuleDialog,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('time_capsules')
            .where('userId', isEqualTo: _user.uid)
            .orderBy('unlockDate', descending: false)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Erreur lors du chargement des capsules : ${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            );
          }

          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.hourglass_empty_rounded, size: 64, color: Colors.purple.withValues(alpha: 0.5)),
                    const SizedBox(height: 16),
                    Text(
                      'Aucune capsule temporelle',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Écrivez un message secret pour votre futur vous. Il restera verrouillé jusqu\'à la date que vous aurez choisie !',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.purple, foregroundColor: Colors.white),
                      icon: const Icon(Icons.lock_outline),
                      label: const Text('Sceller ma première capsule'),
                      onPressed: _showCreateCapsuleDialog,
                    ),
                  ],
                ),
              ),
            );
          }

          final now = DateTime.now();

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;
              final unlockDate = (data['unlockDate'] as Timestamp).toDate();
              final isReady = now.isAfter(unlockDate);
              final isOpened = data['isOpened'] == true;
              final daysLeft = unlockDate.difference(now).inDays + 1;

              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: isReady ? Colors.green.shade400 : Colors.purple.shade200,
                    width: isReady ? 1.5 : 0.8,
                  ),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: CircleAvatar(
                    backgroundColor: isReady
                        ? (isOpened ? Colors.grey.shade300 : Colors.green.shade100)
                        : Colors.purple.shade50,
                    child: Icon(
                      isReady
                          ? (isOpened ? Icons.drafts_outlined : Icons.mark_email_unread_rounded)
                          : Icons.lock_rounded,
                      color: isReady
                          ? (isOpened ? Colors.grey.shade700 : Colors.green.shade700)
                          : Colors.purple,
                    ),
                  ),
                  title: Text(
                    isReady
                        ? (isOpened ? 'Capsule ouverte' : 'Prête à être ouverte !')
                        : 'S\'ouvre dans $daysLeft jour(s)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isReady
                          ? (isOpened ? Colors.grey.shade800 : Colors.green.shade700)
                          : (isDark ? Colors.white : Colors.black87),
                    ),
                  ),
                  subtitle: Text(
                    'Date d\'ouverture : ${DateFormat('dd MMMM yyyy').format(unlockDate)}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  trailing: isReady
                      ? ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isOpened ? Colors.grey.shade700 : Colors.green.shade600,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => _openCapsule(doc),
                          child: Text(isOpened ? 'Relire' : 'Ouvrir'),
                        )
                      : Icon(Icons.timer_outlined, color: Colors.grey.shade400),
                  onTap: isReady ? () => _openCapsule(doc) : null,
                ),
              );
            },
          );
        },
      ),
    );
  }
}
