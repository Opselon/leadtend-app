import 'package:leadtend_app/core/design_system/accessible_date_picker.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/usecases/pipeline_usecases.dart';
import 'package:material_ui/material_ui.dart';

/// Form dialog for pipeline writes: stays open with the backend error
/// envelope verbatim on failure, closes only after server confirmation.
/// (Same contract as the directory dialogs; kept feature-local so
/// cross-feature imports stay barrel-only.)
Future<bool> _showForm(
  BuildContext context, {
  required String title,
  required String submitLabel,
  required Widget Function() builder,
  required Future<Failure?> Function() onSubmit,
  void Function()? onDispose,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _FormDialog(
      title: title,
      submitLabel: submitLabel,
      builder: builder,
      onSubmit: onSubmit,
      onDispose: onDispose,
    ),
  );
  return result ?? false;
}

class _FormDialog extends StatefulWidget {
  const _FormDialog({
    required this.title,
    required this.submitLabel,
    required this.builder,
    required this.onSubmit,
    this.onDispose,
  });
  final String title;
  final String submitLabel;
  final Widget Function() builder;
  final Future<Failure?> Function() onSubmit;
  final void Function()? onDispose;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    widget.onDispose?.call();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final failure = await widget.onSubmit();
    if (!mounted) return;
    if (failure == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = failure.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                NoticeBanner(message: _error!, isError: true),
                const SizedBox(height: 12),
              ],
              AbsorbPointer(absorbing: _busy, child: widget.builder()),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.submitLabel),
        ),
      ],
    );
  }
}

Widget _field(
  TextEditingController controller,
  String label, {
  bool required = false,
  TextInputType? keyboardType,
  String? helper,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: required ? '$label *' : label,
        helperText: helper,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}

Widget _picker({
  required String label,
  required String? value,
  required List<LinkOption> options,
  required ValueChanged<String?> onChanged,
  bool required = false,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<String?>(
      isExpanded: true,
      initialValue: options.any((o) => o.id == value) ? value : null,
      decoration: InputDecoration(
        labelText: required ? '$label *' : label,
        border: const OutlineInputBorder(),
      ),
      items: [
        if (!required) const DropdownMenuItem<String?>(child: Text('None')),
        for (final option in options)
          DropdownMenuItem<String?>(
            value: option.id,
            child: Text(option.label),
          ),
      ],
      onChanged: onChanged,
    ),
  );
}

/// Create/edit opportunity. Picker data is fetched by the caller only
/// when the dialog opens and only with the matching view permission;
/// an empty option list hides that picker (existing link untouched).
Future<bool> showOpportunityForm(
  BuildContext context, {
  Opportunity? existing,
  List<PipelineStage> stages = const [],
  List<LinkOption> accounts = const [],
  List<LinkOption> leads = const [],
  required Future<Failure?> Function(OpportunityDraft draft) onSubmit,
}) {
  final name = TextEditingController(text: existing?.name ?? '');
  final amount = TextEditingController(
    text: existing?.amountUsd?.toString() ?? '',
  );
  var stageId = existing?.stageId;
  var accountId = existing?.accountId;
  var leadId = existing?.leadId;
  var closeDate = existing?.expectedCloseDate;
  final isCreate = existing == null;
  return _showForm(
    context,
    title: isCreate ? 'New opportunity' : 'Edit opportunity',
    submitLabel: isCreate ? 'Create opportunity' : 'Save changes',
    onDispose: () {
      name.dispose();
      amount.dispose();
    },
    builder: () => StatefulBuilder(
      builder: (context, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(name, 'Name', required: true),
          if (isCreate && stages.isNotEmpty)
            _picker(
              label: 'Pipeline stage',
              value: stageId,
              required: true,
              options: [
                for (final stage in stages) LinkOption(stage.id, stage.name),
              ],
              onChanged: (value) => setState(() => stageId = value),
            ),
          if (isCreate && stages.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: NoticeBanner(
                message:
                    'No pipeline stages are visible to your role, so an '
                    'opportunity cannot be created here.',
                isError: true,
              ),
            ),
          if (accounts.isNotEmpty)
            _picker(
              label: 'Account',
              value: accountId,
              options: accounts,
              onChanged: (value) => setState(() => accountId = value),
            ),
          if (leads.isNotEmpty)
            _picker(
              label: 'Lead',
              value: leadId,
              options: leads,
              onChanged: (value) => setState(() => leadId = value),
            ),
          if (isCreate && accounts.isEmpty && leads.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: NoticeBanner(
                message:
                    'The server requires an account or lead link, but '
                    'neither list is visible to your role.',
                isError: true,
              ),
            ),
          _field(
            amount,
            'Amount (whole USD)',
            keyboardType: TextInputType.number,
            helper: isCreate
                ? 'Leave empty if the amount is unknown.'
                : 'Clearing is not supported by the API; empty keeps '
                      'the current amount.',
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OutlinedButton.icon(
              onPressed: () async {
                final picked = await showAccessibleDatePicker(
                  context: context,
                  initialDate: closeDate ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (picked != null) setState(() => closeDate = picked);
              },
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(
                closeDate == null
                    ? 'Expected close date (optional)'
                    : 'Expected close: ${Fmt.date(closeDate)}',
              ),
            ),
          ),
        ],
      ),
    ),
    onSubmit: () {
      final amountText = amount.text.trim();
      final parsed = amountText.isEmpty ? null : int.tryParse(amountText);
      if (amountText.isNotEmpty && parsed == null) {
        return Future.value(
          const ValidationFailure('Amount must be a whole USD number.'),
        );
      }
      final draft = OpportunityDraft(
        name: name.text,
        stageId: stageId,
        accountId: accountId,
        leadId: leadId,
        amountUsd: parsed,
        expectedCloseDate: closeDate,
      );
      final error = validateOpportunityDraft(draft, isCreate: isCreate);
      if (error != null) return Future.value(ValidationFailure(error));
      return onSubmit(draft);
    },
  );
}

/// Move an opportunity to another stage (records history server-side;
/// status is derived from the target stage).
Future<bool> showMoveOpportunityForm(
  BuildContext context, {
  required Opportunity opportunity,
  required List<PipelineStage> stages,
  required Future<Failure?> Function(String stageId, String? reason) onSubmit,
}) {
  final reason = TextEditingController();
  String? stageId;
  final targets = stages.where((s) => s.id != opportunity.stageId).toList();
  return _showForm(
    context,
    title: 'Move opportunity',
    submitLabel: 'Move',
    onDispose: reason.dispose,
    builder: () => StatefulBuilder(
      builder: (context, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (targets.isEmpty)
            const NoticeBanner(
              message: 'There is no other stage to move to.',
              isError: true,
            )
          else
            _picker(
              label: 'New stage',
              value: stageId,
              required: true,
              options: [
                for (final stage in targets) LinkOption(stage.id, stage.name),
              ],
              onChanged: (value) => setState(() => stageId = value),
            ),
          _field(reason, 'Reason (optional)'),
        ],
      ),
    ),
    onSubmit: () {
      if (stageId == null) {
        return Future.value(const ValidationFailure('Choose the new stage.'));
      }
      return onSubmit(stageId!, reason.text);
    },
  );
}

/// Create/edit pipeline stage.
Future<bool> showStageForm(
  BuildContext context, {
  PipelineStage? existing,
  required Future<Failure?> Function(StageDraft draft) onSubmit,
}) {
  final name = TextEditingController(text: existing?.name ?? '');
  var isWon = existing?.isWon ?? false;
  var isLost = existing?.isLost ?? false;
  final isCreate = existing == null;
  return _showForm(
    context,
    title: isCreate ? 'New stage' : 'Edit stage',
    submitLabel: isCreate ? 'Create stage' : 'Save changes',
    onDispose: name.dispose,
    builder: () => StatefulBuilder(
      builder: (context, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(name, 'Name', required: true),
          SwitchListTile(
            title: const Text('Won stage'),
            subtitle: const Text('Moving an opportunity here marks it won.'),
            value: isWon,
            onChanged: (value) => setState(() {
              isWon = value;
              if (value) isLost = false;
            }),
          ),
          SwitchListTile(
            title: const Text('Lost stage'),
            subtitle: const Text('Moving an opportunity here marks it lost.'),
            value: isLost,
            onChanged: (value) => setState(() {
              isLost = value;
              if (value) isWon = false;
            }),
          ),
          if (isCreate)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'The new stage is appended after the current last stage; '
                'use the reorder arrows to move it.',
              ),
            ),
        ],
      ),
    ),
    onSubmit: () {
      final draft = StageDraft(
        name: name.text,
        position: existing?.position,
        isWon: isWon,
        isLost: isLost,
      );
      final error = validateStageDraft(draft);
      if (error != null) return Future.value(ValidationFailure(error));
      return onSubmit(draft);
    },
  );
}
