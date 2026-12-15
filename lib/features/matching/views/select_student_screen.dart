import 'package:flutter/material.dart';

import '../data/models/student_match.dart';

/// Màn hình chọn một bạn học (ví dụ để mời vào nhóm).
///
/// Nhận danh sách [candidates] qua constructor. Khi bấm "Xác nhận", trả
/// [StudentMatch] đã chọn về màn hình trước bằng `Navigator.pop(context, kq)`;
/// bấm quay lại thì trả về null.
class SelectStudentScreen extends StatefulWidget {
  const SelectStudentScreen({
    super.key,
    required this.candidates,
    this.title = 'Chọn bạn học',
  });

  final List<StudentMatch> candidates;
  final String title;

  @override
  State<SelectStudentScreen> createState() => _SelectStudentScreenState();
}

class _SelectStudentScreenState extends State<SelectStudentScreen> {
  // Id bạn đang chọn: trạng thái cục bộ nên dùng setState.
  String? _selectedId;

  StudentMatch? get _selected {
    for (final student in widget.candidates) {
      if (student.id == _selectedId) return student;
    }
    return null;
  }

  void _confirm() {
    final selected = _selected;
    if (selected == null) return;
    Navigator.pop(context, selected);
  }

  @override
  Widget build(BuildContext context) {
    final candidates = widget.candidates;

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: candidates.isEmpty
          ? const Center(child: Text('Không có bạn học nào để chọn.'))
          : ListView.builder(
              itemCount: candidates.length,
              itemBuilder: (context, index) {
                final student = candidates[index];
                final selected = student.id == _selectedId;
                return ListTile(
                  selected: selected,
                  leading: Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                  ),
                  title: Text(student.fullName),
                  subtitle: Text(
                    [
                      student.className,
                      student.department,
                    ].where((t) => t.trim().isNotEmpty).join(' · '),
                  ),
                  trailing: Text('${student.totalScore} điểm'),
                  onTap: () => setState(() => _selectedId = student.id),
                );
              },
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            // Chưa chọn ai thì vô hiệu hóa nút.
            onPressed: _selected == null ? null : _confirm,
            child: const Text('Xác nhận'),
          ),
        ),
      ),
    );
  }
}
