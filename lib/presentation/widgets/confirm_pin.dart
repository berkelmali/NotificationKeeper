import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/services/vault_service.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/notification_provider.dart';
import '../providers/vault_provider.dart';
import 'pin_pad.dart';

/// Asks for the vault's PIN in a sheet; true when it was entered correctly.
Future<bool> confirmVaultPin(BuildContext context) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _ConfirmPinSheet(),
  );
  return ok == true;
}

/// Whether a backup may be made: the hidden apps are in it, so with a PIN it
/// takes the PIN, unless it was just entered to see them.
Future<bool> mayBackUp(BuildContext context) async {
  final archive = context.read<NotificationProvider>();
  if (archive.hiddenApps.isEmpty || archive.hiddenShown || !context.read<VaultProvider>().hasPin) return true;
  return confirmVaultPin(context);
}

/// Pops with true once the PIN was entered correctly.
class _ConfirmPinSheet extends StatefulWidget {
  const _ConfirmPinSheet();

  @override
  State<_ConfirmPinSheet> createState() => _ConfirmPinSheetState();
}

class _ConfirmPinSheetState extends State<_ConfirmPinSheet> {
  String? _error;
  int _signal = 0;
  bool _busy = false;

  Future<void> _submit(String pin) async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _busy = true);
    final check = await context.read<VaultProvider>().verifyPin(pin);
    if (!mounted) return;
    if (check.isOk) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _busy = false;
      _signal++;
      _error = check.result == PinCheckResult.lockedOut
          ? l10n.vaultLockedOut(formatLockoutTime(check.retryIn ?? Duration.zero))
          : l10n.vaultWrongPin(check.attemptsLeft);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: PinPad(
          title: l10n.vaultConfirmPinTitle,
          submitLabel: l10n.vaultContinue,
          deleteLabel: l10n.deleteDigit,
          enabled: !_busy,
          errorText: _error,
          errorSignal: _signal,
          onSubmit: _submit,
        ),
      ),
    );
  }
}
