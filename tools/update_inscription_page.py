# -*- coding: utf-8 -*-
with open("lib/inscription_page.dart", "r", encoding="utf-8") as f:
    content = f.read()

# 1. Add import
old_import = "import 'main.dart'; // Import pour accéder à HomeBarrePage"
new_import = "import 'main.dart'; // Import pour accéder à HomeBarrePage\nimport 'l10n/app_localizations.dart';"
assert old_import in content, "old_import not found"
content = content.replace(old_import, new_import, 1)

# 2. _selectBirthDate
old_sbd = "helpText: 'Choisissez votre date de naissance',"
new_sbd = "helpText: AppLocalizations.of(context)?.authChooseBirthdate ?? 'Choisissez votre date de naissance',"
assert old_sbd in content, "old_sbd not found"
content = content.replace(old_sbd, new_sbd, 1)

# 3. _sendOtp invalid phone snackbar
old_sop1 = """        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Le numéro de téléphone doit être au format international, par exemple +33612345678.',
            ),
          ),
        );"""
new_sop1 = """        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n?.authInvalidPhoneFormat ??
                  'Le numéro de téléphone doit être au format international, par exemple +33612345678.',
            ),
          ),
        );"""
assert old_sop1 in content, "old_sop1 not found"
content = content.replace(old_sop1, new_sop1, 1)

# 4. _sendOtp verificationFailed snackbar
old_sop2 = """          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erreur : ${e.message ?? e.code}'),
              duration: const Duration(seconds: 6),
            ),
          );"""
new_sop2 = """          final errPrefix = AppLocalizations.of(context)?.authErrorPrefix ?? 'Erreur :';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$errPrefix ${e.message ?? e.code}'),
              duration: const Duration(seconds: 6),
            ),
          );"""
assert old_sop2 in content, "old_sop2 not found"
content = content.replace(old_sop2, new_sop2, 1)

# 5. _verifyOtpAndProceed invalid OTP snackbar
old_vop = """      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Code OTP invalide ou expiré.')),
      );"""
new_vop = """      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authOtpInvalidOrExpired ??
                'Code OTP invalide ou expiré.',
          ),
        ),
      );"""
assert old_vop in content, "old_vop not found"
content = content.replace(old_vop, new_vop, 1)

# 6. _checkPhoneAndSendOtp empty phone prompt
old_cpo = """    if (_phoneNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez entrer votre numéro de téléphone.'),
        ),
      );
      return;
    }"""
new_cpo = """    if (_phoneNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authEnterPhonePrompt ??
                'Veuillez entrer votre numéro de téléphone.',
          ),
        ),
      );
      return;
    }"""
assert old_cpo in content, "old_cpo not found"
content = content.replace(old_cpo, new_cpo, 1)

# 7. _checkRecoveryOldNumber
old_cro1 = """    if (_oldPhoneNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Veuillez entrer votre ancien numéro.')),
      );
      return;
    }"""
new_cro1 = """    if (_oldPhoneNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authEnterOldPhonePrompt ??
                'Veuillez entrer votre ancien numéro.',
          ),
        ),
      );
      return;
    }"""
assert old_cro1 in content, "old_cro1 not found"
content = content.replace(old_cro1, new_cro1, 1)

old_cro2 = """      if (userQuery.docs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Aucun compte trouvé avec cet ancien numéro.'),
          ),
        );
        return;
      }"""
new_cro2 = """      if (userQuery.docs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.authNoAccountFoundOldPhone ??
                  'Aucun compte trouvé avec cet ancien numéro.',
            ),
          ),
        );
        return;
      }"""
assert old_cro2 in content, "old_cro2 not found"
content = content.replace(old_cro2, new_cro2, 1)

old_cro3 = """      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Une erreur est survenue.')));"""
new_cro3 = """      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authErrorOccurred ??
                'Une erreur est survenue.',
          ),
        ),
      );"""
assert old_cro3 in content, "old_cro3 not found"
content = content.replace(old_cro3, new_cro3, 1)

# 8. _signInAndNavigate
old_san = """      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Connexion échouée : $e'),
          duration: const Duration(seconds: 6),
        ),
      );"""
new_san = """      final failPrefix = AppLocalizations.of(context)?.authLoginFailedPrefix ?? 'Connexion échouée :';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$failPrefix $e'),
          duration: const Duration(seconds: 6),
        ),
      );"""
assert old_san in content, "old_san not found"
content = content.replace(old_san, new_san, 1)

# 9. _createAccount
old_cac1 = """    if (!_acceptTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vous devez accepter les Conditions d\\'utilisation (EULA) et la Politique de confidentialité.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }"""
new_cac1 = """    if (!_acceptTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authMustAcceptTerms ??
                'Vous devez accepter les Conditions d\\'utilisation (EULA) et la Politique de confidentialité.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }"""
assert old_cac1 in content, "old_cac1 not found"
content = content.replace(old_cac1, new_cac1, 1)

old_cac2 = """        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Erreur lors de la création du profil."),
          ),
        );"""
new_cac2 = """        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.authProfileCreationError ??
                  "Erreur lors de la création du profil.",
            ),
          ),
        );"""
assert old_cac2 in content, "old_cac2 not found"
content = content.replace(old_cac2, new_cac2, 1)

# 10. _submitRecoveryRequest
old_srr1 = """    if (!_formKey.currentState!.validate() || _birthDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Complétez tous les champs requis.')),
      );
      return;
    }"""
new_srr1 = """    if (!_formKey.currentState!.validate() || _birthDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authCompleteRequiredFields ??
                'Complétez tous les champs requis.',
          ),
        ),
      );
      return;
    }"""
assert old_srr1 in content, "old_srr1 not found"
content = content.replace(old_srr1, new_srr1, 1)

old_srr2 = """    if (_recoveryUserUid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Compte à récupérer introuvable.')),
      );
      return;
    }"""
new_srr2 = """    if (_recoveryUserUid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authAccountToRecoverNotFound ??
                'Compte à récupérer introuvable.',
          ),
        ),
      );
      return;
    }"""
assert old_srr2 in content, "old_srr2 not found"
content = content.replace(old_srr2, new_srr2, 1)

old_srr3 = """      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Demande envoyée. Votre compte sera débloqué après validation Firebase.',
          ),
        ),
      );"""
new_srr3 = """      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authRecoveryRequestSent ??
                'Demande envoyée. Votre compte sera débloqué après validation Firebase.',
          ),
        ),
      );"""
assert old_srr3 in content, "old_srr3 not found"
content = content.replace(old_srr3, new_srr3, 1)

old_srr4 = """        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors de l\\'envoi de la demande : $e')),
        );"""
new_srr4 = """        final errPrefix = AppLocalizations.of(context)?.authRecoveryErrorPrefix ?? 'Erreur lors de l\\'envoi de la demande :';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$errPrefix $e')),
        );"""
assert old_srr4 in content, "old_srr4 not found"
content = content.replace(old_srr4, new_srr4, 1)

# 11. _sendRecoveryEmailDraft
old_sred = "final subject = Uri.encodeComponent('Demande de récupération Daytalia');"
new_sred = "final subject = Uri.encodeComponent(AppLocalizations.of(context)?.authRecoveryEmailSubject ?? 'Demande de récupération Daytalia');"
assert old_sred in content, "old_sred not found"
content = content.replace(old_sred, new_sred, 1)

# 12. _checkUsername
old_cu = "_usernameError = doc.exists ? 'Ce pseudo est déjà pris' : '';"
new_cu = "_usernameError = doc.exists ? (AppLocalizations.of(context)?.authUsernameTaken ?? 'Ce pseudo est déjà pris') : '';"
assert old_cu in content, "old_cu not found"
content = content.replace(old_cu, new_cu, 1)

# 13. _buildPhoneInputUI
old_bp_header = """          Text(
            'Entrez votre numéro pour continuer',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Recevez un code pour vous connecter ou démarrer la création de votre compte.',
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, height: 1.4),
          ),"""
new_bp_header = """          Text(
            Theme.of(context) != null ? (AppLocalizations.of(context)?.authEnterPhoneTitle ?? 'Entrez votre numéro pour continuer') : '',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AppLocalizations.of(context)?.authEnterPhoneSubtitle ??
                'Recevez un code pour vous connecter ou démarrer la création de votre compte.',
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, height: 1.4),
          ),"""
assert old_bp_header in content, "old_bp_header not found"
content = content.replace(old_bp_header, new_bp_header, 1)

old_bp_phone = "labelText: 'Numéro de téléphone',"
new_bp_phone = "labelText: AppLocalizations.of(context)?.authPhoneNumberLabel ?? 'Numéro de téléphone',"
# Notice there are two IntlPhoneFields (one in _buildPhoneInputUI and one in _buildEnterPhoneUI). We replace both!
content = content.replace(old_bp_phone, new_bp_phone)

old_bp_btn = """                    : const Text(
                      'Continuer',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),"""
new_bp_btn = """                    : Text(
                      AppLocalizations.of(context)?.authContinueBtn ?? 'Continuer',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),"""
assert old_bp_btn in content, "old_bp_btn not found"
content = content.replace(old_bp_btn, new_bp_btn, 1)

old_bp_rec = "child: const Text('Récupérer mon compte'),"
new_bp_rec = "child: Text(AppLocalizations.of(context)?.authRecoverAccountBtn ?? 'Récupérer mon compte'),"
assert old_bp_rec in content, "old_bp_rec not found"
content = content.replace(old_bp_rec, new_bp_rec, 1)

old_bp_terms = """          Text(
            "En continuant, vous confirmez avoir plus de 13 ans et accepter nos Conditions d'utilisation (EULA) et notre Politique de confidentialité.",
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, fontSize: 11, height: 1.3),
          ),"""
new_bp_terms = """          Text(
            AppLocalizations.of(context)?.authTermsNotice ??
                "En continuant, vous confirmez avoir plus de 13 ans et accepter nos Conditions d'utilisation (EULA) et notre Politique de confidentialité.",
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, fontSize: 11, height: 1.3),
          ),"""
assert old_bp_terms in content, "old_bp_terms not found"
content = content.replace(old_bp_terms, new_bp_terms, 1)

# 14. _buildEnterPhoneUI
old_bep_hint = """    final hintText =
        isOldNumber
            ? 'Entrez le numéro associé à votre compte'
            : 'Entrez votre nouveau numéro';"""
new_bep_hint = """    final l10n = AppLocalizations.of(context);
    final hintText =
        isOldNumber
            ? (l10n?.authEnterOldNumberTitle ?? 'Entrez le numéro associé à votre compte')
            : (l10n?.authEnterNewNumberTitle ?? 'Entrez votre nouveau numéro');"""
assert old_bep_hint in content, "old_bep_hint not found"
content = content.replace(old_bep_hint, new_bep_hint, 1)

old_bep_sub = """          Text(
            isOldNumber
                ? 'Nous allons identifier le compte associé à ce numéro.'
                : 'Nous allons envoyer un code sur votre nouveau numéro.',
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, height: 1.4),
          ),"""
new_bep_sub = """          Text(
            isOldNumber
                ? (l10n?.authOldNumberSubtitle ?? 'Nous allons identifier le compte associé à ce numéro.')
                : (l10n?.authNewNumberSubtitle ?? 'Nous allons envoyer un code sur votre nouveau numéro.'),
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, height: 1.4),
          ),"""
assert old_bep_sub in content, "old_bep_sub not found"
content = content.replace(old_bep_sub, new_bep_sub, 1)

old_bep_btn = """                    : Text(
                      isOldNumber ? 'Continuer' : 'Envoyer le code',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),"""
new_bep_btn = """                    : Text(
                      isOldNumber
                          ? (l10n?.authContinueBtn ?? 'Continuer')
                          : (l10n?.authSendCodeBtn ?? 'Envoyer le code'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),"""
assert old_bep_btn in content, "old_bep_btn not found"
content = content.replace(old_bep_btn, new_bep_btn, 1)

# 15. _buildOtpUI
old_botp1 = """        Text(
          'Entrez le code envoyé au\\n$phoneNumber',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, color: textColor),
        ),"""
new_botp1 = """        Text(
          '${AppLocalizations.of(context)?.authOtpSentTo ?? 'Entrez le code envoyé au'}\\n$phoneNumber',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, color: textColor),
        ),"""
assert old_botp1 in content, "old_botp1 not found"
content = content.replace(old_botp1, new_botp1, 1)

old_botp2 = "labelText: 'Code de vérification',"
new_botp2 = "labelText: AppLocalizations.of(context)?.authVerificationCodeLabel ?? 'Code de vérification',"
assert old_botp2 in content, "old_botp2 not found"
content = content.replace(old_botp2, new_botp2, 1)

old_botp3 = """                  : const Text(
                    'Vérifier',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),"""
new_botp3 = """                  : Text(
                    AppLocalizations.of(context)?.authVerifyBtn ?? 'Vérifier',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),"""
assert old_botp3 in content, "old_botp3 not found"
content = content.replace(old_botp3, new_botp3, 1)

# 16. _buildRecoveryInfoUI
old_rec_hdr = """          Text(
            'Finalisez la récupération de votre compte',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Le nouveau numéro a été vérifié. Complétez les informations pour envoyer la demande de déblocage.',
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, height: 1.4),
          ),"""
new_rec_hdr = """          Text(
            AppLocalizations.of(context)?.authFinalizeRecoveryTitle ?? 'Finalisez la récupération de votre compte',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AppLocalizations.of(context)?.authFinalizeRecoverySubtitle ??
                'Le nouveau numéro a été vérifié. Complétez les informations pour envoyer la demande de déblocage.',
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, height: 1.4),
          ),"""
assert old_rec_hdr in content, "old_rec_hdr not found"
content = content.replace(old_rec_hdr, new_rec_hdr, 1)

old_rec_f1 = """          _buildTextField(
            controller: _nameController,
            label: 'Nom Prénom',
            icon: Icons.person_outline,
            isDarkMode: isDarkMode,
            validator:
                (v) =>
                    (v == null || v.trim().isEmpty)
                        ? 'Veuillez entrer votre nom et prénom'
                        : null,
          ),"""
new_rec_f1 = """          _buildTextField(
            controller: _nameController,
            label: AppLocalizations.of(context)?.authFullNameLabel ?? 'Nom Prénom',
            icon: Icons.person_outline,
            isDarkMode: isDarkMode,
            validator:
                (v) =>
                    (v == null || v.trim().isEmpty)
                        ? (AppLocalizations.of(context)?.authFullNameRequired ?? 'Veuillez entrer votre nom et prénom')
                        : null,
          ),"""
assert old_rec_f1 in content, "old_rec_f1 not found"
content = content.replace(old_rec_f1, new_rec_f1, 1)

old_rec_f2 = """              child: _buildTextField(
                controller: _birthDateController,
                label: 'Date de naissance',
                icon: Icons.cake_outlined,
                isDarkMode: isDarkMode,
                validator:
                    (_) =>
                        _birthDate == null
                            ? 'Veuillez choisir votre date de naissance'
                            : null,
              ),"""
new_rec_f2 = """              child: _buildTextField(
                controller: _birthDateController,
                label: AppLocalizations.of(context)?.authBirthDateLabel ?? 'Date de naissance',
                icon: Icons.cake_outlined,
                isDarkMode: isDarkMode,
                validator:
                    (_) =>
                        _birthDate == null
                            ? (AppLocalizations.of(context)?.authBirthDateRequired ?? 'Veuillez choisir votre date de naissance')
                            : null,
              ),"""
# Note: appears in both recovery and new user info! Replace all
content = content.replace(old_rec_f2, new_rec_f2)

old_rec_f3 = """          _buildTextField(
            controller: _usernameController,
            label: 'Pseudo',
            icon: Icons.alternate_email,
            isDarkMode: isDarkMode,
            onChanged: _checkUsername,
            errorText: _usernameError.isEmpty ? null : _usernameError,
            suffixIcon:
                _isCheckingUsername
                    ? Padding(
                      padding: const EdgeInsets.all(14.0),
                      child: SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: btnColor,
                        ),
                      ),
                    )
                    : null,
            validator: (v) {
              if (v == null || v.isEmpty) return 'Veuillez entrer un pseudo';
              if (v.length < 3)
                return 'Le pseudo doit faire au moins 3 caractères';
              if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(v))
                return 'Format invalide (lettres, chiffres, _ )';
              return null;
            },
          ),"""
new_rec_f3 = """          _buildTextField(
            controller: _usernameController,
            label: AppLocalizations.of(context)?.authUsernameLabel ?? 'Pseudo',
            icon: Icons.alternate_email,
            isDarkMode: isDarkMode,
            onChanged: _checkUsername,
            errorText: _usernameError.isEmpty ? null : _usernameError,
            suffixIcon:
                _isCheckingUsername
                    ? Padding(
                      padding: const EdgeInsets.all(14.0),
                      child: SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: btnColor,
                        ),
                      ),
                    )
                    : null,
            validator: (v) {
              final l10n = AppLocalizations.of(context);
              if (v == null || v.isEmpty) return l10n?.authUsernameRequired ?? 'Veuillez entrer un pseudo';
              if (v.length < 3)
                return l10n?.authUsernameMinLength ?? 'Le pseudo doit faire au moins 3 caractères';
              if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(v))
                return l10n?.authUsernameInvalidFormat ?? 'Format invalide (lettres, chiffres, _ )';
              return null;
            },
          ),"""
# Note: appears in both recovery and new user info! Replace all
content = content.replace(old_rec_f3, new_rec_f3)

old_rec_note = """            child: Text(
              'Votre demande sera envoyée à corentinparrel2@gmail.com et enregistrée dans Firebase en attente de validation.',
              style: TextStyle(color: subtitleColor, height: 1.4, fontSize: 13),
              textAlign: TextAlign.center,
            ),"""
new_rec_note = """            child: Text(
              AppLocalizations.of(context)?.authRecoveryEmailNotice ??
                  'Votre demande sera envoyée à corentinparrel2@gmail.com et enregistrée dans Firebase en attente de validation.',
              style: TextStyle(color: subtitleColor, height: 1.4, fontSize: 13),
              textAlign: TextAlign.center,
            ),"""
assert old_rec_note in content, "old_rec_note not found"
content = content.replace(old_rec_note, new_rec_note, 1)

old_rec_btn = """                    : const Text(
                      'Envoyer ma demande',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),"""
new_rec_btn = """                    : Text(
                      AppLocalizations.of(context)?.authSendRecoveryRequestBtn ?? 'Envoyer ma demande',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),"""
assert old_rec_btn in content, "old_rec_btn not found"
content = content.replace(old_rec_btn, new_rec_btn, 1)

# 17. _buildNewUserInfoUI
old_nui_hdr = """          Text(
            'Finalisez votre inscription',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Créez votre profil pour personnaliser votre espace Daytalia.',
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, height: 1.4),
          ),"""
new_nui_hdr = """          Text(
            AppLocalizations.of(context)?.authFinalizeSignupTitle ?? 'Finalisez votre inscription',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AppLocalizations.of(context)?.authFinalizeSignupSubtitle ??
                'Créez votre profil pour personnaliser votre espace Daytalia.',
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, height: 1.4),
          ),"""
assert old_nui_hdr in content, "old_nui_hdr not found"
content = content.replace(old_nui_hdr, new_nui_hdr, 1)

old_nui_names = """              Expanded(
                child: _buildTextField(
                  controller: _firstNameController,
                  label: 'Prénom',
                  icon: Icons.person_outline,
                  isDarkMode: isDarkMode,
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Requis' : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTextField(
                  controller: _lastNameController,
                  label: 'Nom',
                  icon: Icons.badge_outlined,
                  isDarkMode: isDarkMode,
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Requis' : null,
                ),
              ),"""
new_nui_names = """              Expanded(
                child: _buildTextField(
                  controller: _firstNameController,
                  label: AppLocalizations.of(context)?.authFirstNameLabel ?? 'Prénom',
                  icon: Icons.person_outline,
                  isDarkMode: isDarkMode,
                  validator: (v) => (v == null || v.trim().isEmpty) ? (AppLocalizations.of(context)?.authRequiredField ?? 'Requis') : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTextField(
                  controller: _lastNameController,
                  label: AppLocalizations.of(context)?.authLastNameLabel ?? 'Nom',
                  icon: Icons.badge_outlined,
                  isDarkMode: isDarkMode,
                  validator: (v) => (v == null || v.trim().isEmpty) ? (AppLocalizations.of(context)?.authRequiredField ?? 'Requis') : null,
                ),
              ),"""
assert old_nui_names in content, "old_nui_names not found"
content = content.replace(old_nui_names, new_nui_names, 1)

old_nui_qol = """          Text(
            "Votre qualité de vie actuelle : ${_qualityOfLife.toInt()}",
            style: TextStyle(
              fontSize: 16,
              color: textColor,
              fontWeight: FontWeight.w600,
            ),
          ),"""
new_nui_qol = """          Text(
            "${AppLocalizations.of(context)?.authCurrentQualityOfLife ?? 'Votre qualité de vie actuelle :'} ${_qualityOfLife.toInt()}",
            style: TextStyle(
              fontSize: 16,
              color: textColor,
              fontWeight: FontWeight.w600,
            ),
          ),"""
assert old_nui_qol in content, "old_nui_qol not found"
content = content.replace(old_nui_qol, new_nui_qol, 1)

old_nui_cgu = """                    Text(
                      "J'accepte les ",
                      style: TextStyle(color: subtitleColor, fontSize: 13),
                    ),
                    GestureDetector(
                      onTap: () => _openLegalLink('https://parrel.vercel.app/terms'),
                      child: Text(
                        "Conditions d'utilisation (EULA)",
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                    Text(
                      " et la ",
                      style: TextStyle(color: subtitleColor, fontSize: 13),
                    ),
                    GestureDetector(
                      onTap: () => _openLegalLink('https://parrel.vercel.app/privacy'),
                      child: Text(
                        "Politique de confidentialité",
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),"""
new_nui_cgu = """                    Text(
                      AppLocalizations.of(context)?.authAcceptPrefix ?? "J'accepte les ",
                      style: TextStyle(color: subtitleColor, fontSize: 13),
                    ),
                    GestureDetector(
                      onTap: () => _openLegalLink('https://parrel.vercel.app/terms'),
                      child: Text(
                        AppLocalizations.of(context)?.authTermsEula ?? "Conditions d'utilisation (EULA)",
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                    Text(
                      AppLocalizations.of(context)?.authAndThe ?? " et la ",
                      style: TextStyle(color: subtitleColor, fontSize: 13),
                    ),
                    GestureDetector(
                      onTap: () => _openLegalLink('https://parrel.vercel.app/privacy'),
                      child: Text(
                        AppLocalizations.of(context)?.authPrivacyPolicyLink ?? "Politique de confidentialité",
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),"""
assert old_nui_cgu in content, "old_nui_cgu not found"
content = content.replace(old_nui_cgu, new_nui_cgu, 1)

old_nui_btn = """                    : const Text(
                      "Terminer l'inscription",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),"""
new_nui_btn = """                    : Text(
                      AppLocalizations.of(context)?.authFinishSignupBtn ?? "Terminer l'inscription",
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),"""
assert old_nui_btn in content, "old_nui_btn not found"
content = content.replace(old_nui_btn, new_nui_btn, 1)

with open("lib/inscription_page.dart", "w", encoding="utf-8") as f:
    f.write(content)

print("Successfully replaced all strings in lib/inscription_page.dart")
