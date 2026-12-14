import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/viewmodels/auth_viewmodel.dart';
import '../data/booking_repository.dart';
import '../data/models/room.dart';
import '../data/room_repository.dart';
import '../viewmodels/room_viewmodel.dart';

/// Màn hình thêm mới hoặc chỉnh sửa thông tin phòng học cho `MANAGER`.
class RoomFormScreen extends StatefulWidget {
  const RoomFormScreen({
    super.key,
    this.room,
    this.roomViewModel,
    this.managerId,
  });

  /// `null` khi tạo phòng mới; khác `null` khi chỉnh sửa phòng hiện có.
  final Room? room;
  final RoomViewModel? roomViewModel;
  final String? managerId;

  @override
  State<RoomFormScreen> createState() => _RoomFormScreenState();
}

class _RoomFormScreenState extends State<RoomFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _buildingController = TextEditingController();
  final TextEditingController _capacityController = TextEditingController();
  final TextEditingController _equipmentController = TextEditingController();

  RoomViewModel? _ownedViewModel;
  late RoomViewModel _viewModel;
  bool _isActive = true;
  bool _initialized = false;

  bool get _isEditing => widget.room != null;

  T? _maybeRead<T>({bool listen = false}) {
    try {
      return Provider.of<T>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    final room = widget.room;
    if (room != null) {
      _nameController.text = room.name;
      _buildingController.text = room.building;
      _capacityController.text = room.capacity.toString();
      _equipmentController.text = room.equipment.join(', ');
      _isActive = room.isActive;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final providedVm = widget.roomViewModel ?? _maybeRead<RoomViewModel>();
    if (providedVm != null) {
      _viewModel = providedVm;
    } else {
      _ownedViewModel = RoomViewModel(
        roomRepository: RoomRepository(),
        bookingRepository: BookingRepository(),
      );
      _viewModel = _ownedViewModel!;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _buildingController.dispose();
    _capacityController.dispose();
    _equipmentController.dispose();
    _ownedViewModel?.dispose();
    super.dispose();
  }

  List<String> _parseEquipment() {
    return _equipmentController.text
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final managerId =
        widget.managerId ?? _maybeRead<AuthViewModel>()?.currentUser?.id;
    if (managerId == null) return;

    final name = _nameController.text.trim();
    final building = _buildingController.text.trim();
    final capacity = int.parse(_capacityController.text.trim());
    final equipment = _parseEquipment();

    final Room? saved;
    if (_isEditing) {
      saved = await _viewModel.updateRoom(
        managerId: managerId,
        roomId: widget.room!.id,
        name: name,
        building: building,
        capacity: capacity,
        isActive: _isActive,
        equipment: equipment,
      );
    } else {
      saved = await _viewModel.createRoom(
        managerId: managerId,
        name: name,
        building: building,
        capacity: capacity,
        isActive: _isActive,
        equipment: equipment,
      );
    }

    if (!mounted) return;
    if (saved != null) {
      Navigator.pop(context, saved);
    } else {
      final message =
          _viewModel.actionError ?? 'Không thể lưu thông tin phòng.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing ? 'Sửa phòng ${widget.room!.name}' : 'Thêm phòng mới',
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Tên phòng *',
                hintText: 'Ví dụ: B101',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.next,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Vui lòng nhập tên phòng.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _buildingController,
              decoration: const InputDecoration(
                labelText: 'Tòa nhà',
                hintText: 'Ví dụ: Tòa B',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _capacityController,
              decoration: const InputDecoration(
                labelText: 'Sức chứa (số người) *',
                hintText: 'Ví dụ: 8',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              validator: (value) {
                final parsed = int.tryParse((value ?? '').trim());
                if (parsed == null || parsed <= 0) {
                  return 'Sức chứa phải là số nguyên lớn hơn 0.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _equipmentController,
              decoration: const InputDecoration(
                labelText: 'Thiết bị (phân tách bằng dấu phẩy)',
                hintText: 'Ví dụ: Máy chiếu, Bảng trắng, Điều hòa',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Phòng đang hoạt động'),
              value: _isActive,
              onChanged: (value) => setState(() => _isActive = value),
            ),
            const SizedBox(height: 20),
            ListenableBuilder(
              listenable: _viewModel,
              builder: (context, _) {
                return SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _viewModel.isSubmitting ? null : _submit,
                    icon: _viewModel.isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save),
                    label: Text(
                      _viewModel.isSubmitting
                          ? 'Đang lưu...'
                          : (_isEditing ? 'Cập nhật phòng' : 'Tạo phòng'),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
