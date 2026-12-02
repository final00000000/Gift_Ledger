import 'package:gift_ledger/widgets/app_selection.dart';
import 'package:flutter/material.dart';

import '../../models/guest.dart';
import '../../services/ledger/ledger_service.dart';
import '../../services/security_service.dart';
import '../../theme/app_theme.dart';
import '../ledger/ledger_primitives.dart';
import '../ledger/ledger_design.dart';
import '../privacy/privacy_guard.dart';
import '../privacy_aware_text.dart';
import 'contact_components.dart';

Future<Guest?> showContactEditor(
  BuildContext context, {
  required LedgerService service,
  Guest? contact,
}) =>
    showModalBottomSheet<Guest>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.ledgerColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => PrivacyGuard(
          child: ContactEditor(service: service, contact: contact)),
    );

class ContactEditor extends StatefulWidget {
  const ContactEditor({super.key, required this.service, this.contact});
  final LedgerService service;
  final Guest? contact;

  @override
  State<ContactEditor> createState() => _ContactEditorState();
}

class _ContactEditorState extends State<ContactEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.contact?.name);
  late final _aliases =
      TextEditingController(text: widget.contact?.aliases.join('、'));
  late final _phone = TextEditingController(text: widget.contact?.phone);
  late final _note = TextEditingController(text: widget.contact?.note);
  late String _relationship =
      widget.contact?.relationship ?? RelationshipTypes.friend;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in [_name, _aliases, _phone, _note]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving ||
        !SecurityService().isUnlocked.value ||
        !_form.currentState!.validate()) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final aliases = _aliases.text
        .split(RegExp(r'[,，、\n]'))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty && value != _name.text.trim())
        .toSet()
        .toList(growable: false);
    final guest =
        (widget.contact ?? Guest(name: '', relationship: _relationship))
            .copyWith(
      name: _name.text.trim(),
      aliases: aliases,
      relationship: _relationship,
      phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    );
    try {
      final id = await widget.service.saveContact(guest);
      if (mounted) Navigator.pop(context, guest.copyWith(id: id));
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = contactError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final relationships = {...RelationshipTypes.all, _relationship}.toList();
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final height = (MediaQuery.sizeOf(context).height - keyboard) * .88;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SizedBox(
        height: height,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LedgerSheetHandle(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 12, 16),
                  child: Row(children: [
                    Expanded(
                        child: Text(widget.contact == null ? '添一位联系人' : '整理联系人',
                            style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: context.ledgerColors.ink))),
                    IconButton(
                        tooltip: '关闭',
                        onPressed:
                            _saving ? null : () => Navigator.maybePop(context),
                        icon: Icon(Icons.close_rounded,
                            color: context.ledgerColors.muted)),
                  ]),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('基本资料',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: context.ledgerColors.muted)),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _name,
                            maxLength: 60,
                            textInputAction: TextInputAction.next,
                            decoration:
                                ledgerInputDecoration(context, labelText: '姓名'),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                    ? '请填写姓名'
                                    : null,
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _aliases,
                            maxLength: 240,
                            textInputAction: TextInputAction.next,
                            decoration: ledgerInputDecoration(context,
                                labelText: '别名 / 称呼',
                                hintText: '如：大舅、老张，用顿号分隔'),
                          ),
                          const SizedBox(height: 8),
                          AppSelectionField<String>(
                            initialValue: _relationship,
                            decoration:
                                ledgerInputDecoration(context, labelText: '关系'),
                            items: relationships
                                .map((value) => DropdownMenuItem(
                                    value: value,
                                    child: PrivacyAwareText(value, mask: '关系')))
                                .toList(),
                            onChanged: _saving
                                ? null
                                : (value) =>
                                    setState(() => _relationship = value!),
                          ),
                          const SizedBox(height: 12),
                          Text('同名的人会保留独立身份，备注可帮助区分。',
                              style: TextStyle(
                                  fontSize: 13,
                                  height: 1.5,
                                  color: context.ledgerColors.muted)),
                          Padding(
                              padding: const EdgeInsets.symmetric(vertical: 22),
                              child: Divider(
                                  height: 1, color: context.ledgerColors.line)),
                          Text('补充资料 · 选填',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: context.ledgerColors.muted)),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _phone,
                            maxLength: 40,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            decoration: ledgerInputDecoration(context,
                                labelText: '联系方式（选填）'),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _note,
                            minLines: 2,
                            maxLines: 4,
                            maxLength: 300,
                            decoration: ledgerInputDecoration(context,
                                labelText: '区别说明 / 备注', hintText: '如：项目组、住在老家'),
                          ),
                          if (_error != null)
                            LedgerNoticeBanner(
                                message: _error!, tone: LedgerNoticeTone.error),
                        ],
                      ),
                    ),
                  ),
                ),
                LedgerBottomBar(
                    child: FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.check_rounded),
                  label: Text(_saving ? '正在保存' : '保存联系人'),
                )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
