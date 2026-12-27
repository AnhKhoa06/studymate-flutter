import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/validators.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../viewmodels/group_viewmodel.dart';

/// Màn hình tạo nhóm học tập mới dùng Form, GlobalKey và TextEditingController.
class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _subjectController = TextEditingController();
  final _nameFocusNode = FocusNode();
  final _subjectFocusNode = FocusNode();

  @override
  void dispose() {
    _nameController.dispose();
    _subjectController.dispose();
    _nameFocusNode.dispose();
    _subjectFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      if (_nameController.text.trim().isEmpty) {
        _nameFocusNode.requestFocus();
      }
      return;
    }

    final user = context.read<AuthViewModel>().currentUser;
    if (user == null || !user.isStudent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chỉ sinh viên mới có quyền tạo nhóm học.'),
        ),
      );
      return;
    }

    final groupVm = context.read<GroupViewModel>();
    final created = await groupVm.createGroup(
      name: _nameController.text,
      subject: _subjectController.text,
      leaderId: user.id,
    );

    if (!mounted) return;

    if (created != null) {
      Navigator.of(context).pop(created);
      return;
    }

    final errorMessage = groupVm.error ?? 'Không thể tạo nhóm học mới.';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(errorMessage)));
  }

  @override
  Widget build(BuildContext context) {
    final groupVm = context.read<GroupViewModel>();

    return Scaffold(
      appBar: AppBar(title: const Text('Tạo nhóm học')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListenableBuilder(
              listenable: groupVm,
              builder: (context, _) {
                return Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _nameController,
                        focusNode: _nameFocusNode,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Tên nhóm học *',
                          hintText: 'Ví dụ: Nhóm Flutter Tối T3',
                          prefixIcon: Icon(Icons.groups_outlined),
                        ),
                        validator: (value) => Validators.requiredField(
                          value,
                          fieldName: 'tên nhóm',
                        ),
                        onFieldSubmitted: (_) {
                          _subjectFocusNode.requestFocus();
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _subjectController,
                        focusNode: _subjectFocusNode,
                        textInputAction: TextInputAction.done,
                        decoration: const InputDecoration(
                          labelText: 'Môn học (tùy chọn)',
                          hintText: 'Ví dụ: Lập trình di động',
                          prefixIcon: Icon(Icons.book_outlined),
                        ),
                        onFieldSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: groupVm.isSubmitting ? null : _submit,
                        icon: groupVm.isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.add),
                        label: Text(
                          groupVm.isSubmitting
                              ? 'Đang tạo nhóm...'
                              : 'Tạo nhóm',
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
