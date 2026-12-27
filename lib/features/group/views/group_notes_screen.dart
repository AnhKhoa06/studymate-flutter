import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/validators.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../viewmodels/group_viewmodel.dart';

/// Màn hình tạo, xem, sửa và xóa ghi chú buổi học của nhóm qua NotesStorage.
class GroupNotesScreen extends StatefulWidget {
  const GroupNotesScreen({
    super.key,
    required this.groupId,
    this.groupName = '',
  });

  final String groupId;
  final String groupName;

  @override
  State<GroupNotesScreen> createState() => _GroupNotesScreenState();
}

class _GroupNotesScreenState extends State<GroupNotesScreen> {
  final _formKey = GlobalKey<FormState>();
  final _noteController = TextEditingController();
  final _noteFocusNode = FocusNode();

  bool _isInitialLoading = true;
  bool _hasLoaded = false;

  @override
  void dispose() {
    _noteController.dispose();
    _noteFocusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final groupVm = _maybeReadGroupVm(context);
    if (groupVm != null && !_hasLoaded) {
      _hasLoaded = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadNote(groupVm);
      });
    }
  }

  GroupViewModel? _maybeReadGroupVm(BuildContext context) {
    try {
      return Provider.of<GroupViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _loadNote(GroupViewModel groupVm) async {
    await groupVm.loadNote(widget.groupId);
    if (!mounted) return;
    _noteController.text = groupVm.currentNote;
    setState(() {
      _isInitialLoading = false;
    });
  }

  Future<void> _saveNote(GroupViewModel groupVm) async {
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      _noteFocusNode.requestFocus();
      return;
    }

    final ok = await groupVm.saveNote(widget.groupId, _noteController.text);
    if (!mounted) return;

    final message = ok
        ? 'Đã lưu ghi chú buổi học.'
        : (groupVm.error ?? 'Không thể lưu ghi chú.');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmDeleteNote(GroupViewModel groupVm) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa ghi chú'),
        content: const Text('Bạn có chắc muốn xóa toàn bộ ghi chú của nhóm?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final ok = await groupVm.deleteNote(widget.groupId);
    if (!mounted) return;

    if (ok) {
      _noteController.clear();
    }
    final message = ok
        ? 'Đã xóa ghi chú buổi học.'
        : (groupVm.error ?? 'Không thể xóa ghi chú.');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().currentUser;
    final groupVm = _maybeReadGroupVm(context);

    if (user == null || groupVm == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ghi chú buổi học')),
        body: const Center(child: Text('Không thể tải ghi chú nhóm.')),
      );
    }

    final title = widget.groupName.isNotEmpty
        ? 'Ghi chú · ${widget.groupName}'
        : 'Ghi chú buổi học';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          ListenableBuilder(
            listenable: groupVm,
            builder: (context, _) {
              final hasNote = groupVm.currentNote.isNotEmpty;
              if (!hasNote || _isInitialLoading) {
                return const SizedBox.shrink();
              }
              return IconButton(
                tooltip: 'Xóa ghi chú',
                onPressed: groupVm.isSubmitting
                    ? null
                    : () => _confirmDeleteNote(groupVm),
                icon: const Icon(Icons.delete_outline),
              );
            },
          ),
        ],
      ),
      body: _isInitialLoading
          ? const Center(child: CircularProgressIndicator())
          : ListenableBuilder(
              listenable: groupVm,
              builder: (context, _) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Nội dung ghi chú buổi học',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _noteController,
                              focusNode: _noteFocusNode,
                              minLines: 6,
                              maxLines: 12,
                              textAlignVertical: TextAlignVertical.top,
                              decoration: const InputDecoration(
                                hintText: 'Nhập nội dung cần ôn tập, phân công hoặc tóm tắt buổi học...',
                                border: OutlineInputBorder(),
                                alignLabelWithHint: true,
                              ),
                              validator: (value) => Validators.requiredField(
                                value,
                                fieldName: 'nội dung ghi chú',
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: groupVm.isSubmitting
                                        ? null
                                        : () => _saveNote(groupVm),
                                    icon: groupVm.isSubmitting
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.save_outlined),
                                    label: Text(
                                      groupVm.isSubmitting
                                          ? 'Đang lưu...'
                                          : 'Lưu ghi chú',
                                    ),
                                  ),
                                ),
                                if (groupVm.currentNote.isNotEmpty) ...[
                                  const SizedBox(width: 12),
                                  OutlinedButton.icon(
                                    onPressed: groupVm.isSubmitting
                                        ? null
                                        : () => _confirmDeleteNote(groupVm),
                                    icon: const Icon(Icons.delete_outline),
                                    label: const Text('Xóa'),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
