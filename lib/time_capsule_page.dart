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
  Stream<QuerySnapshot>? _capsulesStream;

  @override
  void initState() {
    super.initState();
    if (_user != null) {
      _capsulesStream =
          FirebaseFirestore.instance
              .collection('time_capsules')
              .where('userId', isEqualTo: _user.uid)
              .snapshots();
    }
  }

  String _formatDate(BuildContext ctx, DateTime date) {
    final locale = Localizations.localeOf(ctx).toLanguageTag();
    try {
      return DateFormat('dd MMMM yyyy', locale).format(date);
    } catch (_) {
      return DateFormat('dd MMMM yyyy', 'fr_FR').format(date);
    }
  }

  // Boîte de dialogue pour créer et sceller une nouvelle capsule
  void _showCreateCapsuleDialog() {
    if (_user == null) return;
    final pageMessenger = ScaffoldMessenger.of(context);
    final controller = TextEditingController();
    final today = DateTime.now();
    DateTime unlockDate = DateTime(
      today.year,
      today.month,
      today.day,
    ).add(const Duration(days: 365));
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (ctx) => StatefulBuilder(
            builder: (modalContext, setModalState) {
              final isDark =
                  Theme.of(modalContext).brightness == Brightness.dark;
              final primaryColor = Theme.of(modalContext).colorScheme.primary;
              final l10n = AppLocalizations.of(modalContext);

              return Container(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 20,
                  bottom: MediaQuery.of(modalContext).viewInsets.bottom + 20,
                ),
                decoration: BoxDecoration(
                  color:
                      isDark
                          ? Theme.of(modalContext).colorScheme.surface
                          : Colors.white,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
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
                          Icon(
                            Icons.hourglass_top_rounded,
                            color: primaryColor,
                            size: 28,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            l10n?.timeCapsuleTitle ?? 'Sceller une Capsule',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n?.timeCapsuleCardDescription ??
                            'Écrivez un message pour votre futur vous. Il restera secret et scellé jusqu\'à la date choisie.',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: controller,
                        maxLines: 5,
                        decoration: InputDecoration(
                          hintText:
                              l10n?.timeCapsuleHint ??
                              'Que veux-tu dire à ton futur toi ? Tes espoirs, tes doutes...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Card(
                        margin: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ListTile(
                          leading: Icon(Icons.lock_clock, color: primaryColor),
                          title: Text(
                            l10n?.timeCapsuleOpeningDate ?? 'Date d\'ouverture',
                          ),
                          subtitle: Text(
                            _formatDate(modalContext, unlockDate),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: primaryColor,
                            ),
                          ),
                          trailing: const Icon(Icons.edit_calendar),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: modalContext,
                              initialDate: unlockDate,
                              firstDate: DateTime.now().add(
                                const Duration(days: 7),
                              ),
                              lastDate: DateTime.now().add(
                                const Duration(days: 365 * 10),
                              ),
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
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon:
                              isSaving
                                  ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                  : const Icon(Icons.lock_outline),
                          label: Text(
                            l10n?.timeCapsuleSealBtn ?? 'Sceller la Capsule',
                          ),
                          onPressed:
                              isSaving
                                  ? null
                                  : () async {
                                    final text = controller.text.trim();
                                    if (text.isEmpty) {
                                      pageMessenger.showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            l10n?.timeCapsuleEmptyMessagePrompt ??
                                                'Veuillez écrire un message pour votre futur vous.',
                                          ),
                                          backgroundColor: Colors.orange,
                                        ),
                                      );
                                      return;
                                    }

                                    setModalState(() => isSaving = true);
                                    try {
                                      await FirebaseFirestore.instance
                                          .collection('time_capsules')
                                          .add({
                                            'userId': _user.uid,
                                            'content': text,
                                            'createdAt':
                                                FieldValue.serverTimestamp(),
                                            'unlockDate': Timestamp.fromDate(
                                              unlockDate,
                                            ),
                                            'isOpened': false,
                                            'notified': false,
                                          });
                                      final dateStr = _formatDate(
                                        modalContext,
                                        unlockDate,
                                      );
                                      if (ctx.mounted) Navigator.pop(ctx);
                                      pageMessenger.showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            l10n?.timeCapsuleSealedUntil(
                                                  dateStr,
                                                ) ??
                                                'Capsule scellée jusqu\'au $dateStr !',
                                          ),
                                          backgroundColor: primaryColor,
                                        ),
                                      );
                                    } catch (e) {
                                      if (modalContext.mounted) {
                                        setModalState(() => isSaving = false);
                                      }
                                      pageMessenger.showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            '${l10n?.timeCapsuleSealError ?? 'Erreur lors du scellement :'} $e',
                                          ),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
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
    ).whenComplete(controller.dispose);
  }

  // Boîte de dialogue pour lire une capsule prête ou déjà ouverte
  void _openCapsule(DocumentSnapshot doc) async {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final bool isOpened = data['isOpened'] == true;
    final content = data['content'] as String? ?? '';
    final unlockDate =
        (data['unlockDate'] as Timestamp?)?.toDate() ?? DateTime.now();
    final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

    // Marquer comme ouverte dans Firestore lors de la première ouverture
    if (!isOpened) {
      try {
        await doc.reference.update({'isOpened': true});
      } catch (e) {
        debugPrint('[TimeCapsule] Erreur update isOpened: $e');
      }
    }

    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final primaryColor = Theme.of(context).colorScheme.primary;

    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                Icon(
                  Icons.mark_email_read_outlined,
                  color: primaryColor,
                  size: 28,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n?.timeCapsuleMessageFromPast ?? 'Message du passé',
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (createdAt != null)
                    Text(
                      l10n?.timeCapsuleWrittenAndUnlock(
                            _formatDate(ctx, createdAt),
                            _formatDate(ctx, unlockDate),
                          ) ??
                          'Écrit le ${_formatDate(ctx, createdAt)} • Prévue pour le ${_formatDate(ctx, unlockDate)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: primaryColor.withValues(alpha: 0.22),
                      ),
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
                tooltip: l10n?.delete ?? 'Supprimer',
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: ctx,
                    builder:
                        (confirmCtx) => AlertDialog(
                          title: Text(
                            l10n?.timeCapsuleDeleteTitle ??
                                'Supprimer la capsule ?',
                          ),
                          content: Text(
                            l10n?.timeCapsuleDeleteConfirm ??
                                'Cette action est irréversible.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(confirmCtx, false),
                              child: Text(l10n?.cancel ?? 'Annuler'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(confirmCtx, true),
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.red,
                              ),
                              child: Text(l10n?.delete ?? 'Supprimer'),
                            ),
                          ],
                        ),
                  );
                  if (confirm == true) {
                    if (ctx.mounted) Navigator.pop(ctx);
                    try {
                      await doc.reference.delete();
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Erreur lors de la suppression : $e'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  }
                },
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n?.close ?? 'Fermer'),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final l10n = AppLocalizations.of(context);

    if (_user == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(l10n?.timeCapsuleTitle ?? 'Capsule Temporelle'),
        ),
        body: Center(
          child: Text(
            l10n?.timeCapsuleSignInPrompt ??
                'Veuillez vous connecter pour voir vos capsules.',
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n?.timeCapsuleTitle ?? 'Capsule Temporelle'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(l10n?.timeCapsuleSealBtn ?? 'Sceller une capsule'),
        onPressed: _showCreateCapsuleDialog,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _capsulesStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  '${l10n?.loadingError ?? 'Erreur de chargement.'} ${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            );
          }

          final docs = List<QueryDocumentSnapshot>.from(
            snapshot.data?.docs ?? [],
          );
          docs.sort((a, b) {
            final dA =
                ((a.data() as Map<String, dynamic>?)?['unlockDate']
                        as Timestamp?)
                    ?.toDate() ??
                DateTime(9999);
            final dB =
                ((b.data() as Map<String, dynamic>?)?['unlockDate']
                        as Timestamp?)
                    ?.toDate() ??
                DateTime(9999);
            return dA.compareTo(dB);
          });
          if (docs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.hourglass_empty_rounded,
                      size: 64,
                      color: primaryColor.withValues(alpha: 0.55),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n?.timeCapsuleEmptyTitle ??
                          'Aucune capsule temporelle',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n?.timeCapsuleEmptyDesc ??
                          'Écrivez un message secret pour votre futur vous. Il restera verrouillé jusqu\'à la date que vous aurez choisie !',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color:
                            isDark
                                ? Colors.grey.shade400
                                : Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.lock_outline),
                      label: Text(
                        l10n?.timeCapsuleSealFirstBtn ??
                            'Sceller ma première capsule',
                      ),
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
              final data = doc.data() as Map<String, dynamic>? ?? {};
              final unlockDate =
                  (data['unlockDate'] as Timestamp?)?.toDate() ??
                  DateTime.now();
              final isReady = !now.isBefore(unlockDate);
              final isOpened = data['isOpened'] == true;
              final todayMidnight = DateTime(now.year, now.month, now.day);
              final unlockMidnight = DateTime(
                unlockDate.year,
                unlockDate.month,
                unlockDate.day,
              );
              final daysLeft = unlockMidnight
                  .difference(todayMidnight)
                  .inDays
                  .clamp(1, 99999);

              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color:
                        isReady
                            ? Colors.green.shade400
                            : primaryColor.withValues(alpha: 0.35),
                    width: isReady ? 1.5 : 0.9,
                  ),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  leading: CircleAvatar(
                    backgroundColor:
                        isReady
                            ? (isOpened
                                ? Colors.grey.shade300
                                : Colors.green.shade100)
                            : primaryColor.withValues(
                              alpha: isDark ? 0.2 : 0.12,
                            ),
                    child: Icon(
                      isReady
                          ? (isOpened
                              ? Icons.drafts_outlined
                              : Icons.mark_email_unread_rounded)
                          : Icons.lock_rounded,
                      color:
                          isReady
                              ? (isOpened
                                  ? Colors.grey.shade700
                                  : Colors.green.shade700)
                              : primaryColor,
                    ),
                  ),
                  title: Text(
                    isReady
                        ? (isOpened
                            ? (l10n?.timeCapsuleOpened ?? 'Capsule ouverte')
                            : (l10n?.timeCapsuleReadyToOpen ??
                                'Prête à être ouverte !'))
                        : (l10n?.timeCapsuleOpensInDays(daysLeft.toString()) ??
                            'S\'ouvre dans $daysLeft jour(s)'),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color:
                          isReady
                              ? (isOpened
                                  ? Colors.grey.shade800
                                  : Colors.green.shade700)
                              : (isDark ? Colors.white : Colors.black87),
                    ),
                  ),
                  subtitle: Text(
                    l10n?.timeCapsuleOpeningDateLabel(
                          _formatDate(context, unlockDate),
                        ) ??
                        'Date d\'ouverture : ${_formatDate(context, unlockDate)}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  trailing:
                      isReady
                          ? ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  isOpened
                                      ? Colors.grey.shade700
                                      : Colors.green.shade600,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => _openCapsule(doc),
                            child: Text(
                              isOpened
                                  ? (l10n?.timeCapsuleRereadBtn ?? 'Relire')
                                  : (l10n?.timeCapsuleOpenBtn ?? 'Ouvrir'),
                            ),
                          )
                          : Icon(
                            Icons.timer_outlined,
                            color: Colors.grey.shade400,
                          ),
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
