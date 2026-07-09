import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../config/constants.dart';
import '../../../../core/utils/validators.dart';
import '../providers/create_room_form_provider.dart';

/// Result payload returned when the user confirms room creation.
class CreateRoomRequest {
  const CreateRoomRequest({
    required this.name,
    required this.accessType,
    this.password,
    required this.maxParticipants,
  });

  final String name;
  final RoomAccessType accessType;
  final String? password;
  final int maxParticipants;
}

/// Dialog for creating a room, letting the host choose a name, access type
/// (public/private/password), an optional password, and a participant cap.
///
/// A stateless `ConsumerWidget`: form controllers/key and the reactive
/// access-type/max-participants fields live in [createRoomFormProvider],
/// an `.autoDispose` provider scoped to exactly this dialog's lifetime.
class CreateRoomDialog extends ConsumerWidget {
  const CreateRoomDialog({super.key});

  static Future<CreateRoomRequest?> show(BuildContext context) {
    return showDialog<CreateRoomRequest>(
      context: context,
      builder: (_) => const CreateRoomDialog(),
    );
  }

  void _submit(BuildContext context, WidgetRef ref) {
    final form = ref.read(createRoomFormProvider.notifier);
    final formState = ref.read(createRoomFormProvider);
    if (!form.formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      CreateRoomRequest(
        name: form.nameController.text.trim(),
        accessType: formState.accessType,
        password: formState.accessType == RoomAccessType.password ? form.passwordController.text : null,
        maxParticipants: formState.maxParticipants.round(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formState = ref.watch(createRoomFormProvider);
    final form = ref.read(createRoomFormProvider.notifier);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Create a room'),
      content: Form(
        key: form.formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: form.nameController,
                decoration: const InputDecoration(labelText: 'Room name'),
                validator: Validators.roomName,
                autofocus: true,
              ),
              const SizedBox(height: 16),
              const Text('Access type', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              SegmentedButton<RoomAccessType>(
                segments: const [
                  ButtonSegment(
                    value: RoomAccessType.public,
                    label: Text('Public'),
                    icon: Icon(Icons.public, size: 16),
                  ),
                  ButtonSegment(
                    value: RoomAccessType.private,
                    label: Text('Private'),
                    icon: Icon(Icons.lock_outline, size: 16),
                  ),
                  ButtonSegment(
                    value: RoomAccessType.password,
                    label: Text('Password'),
                    icon: Icon(Icons.password, size: 16),
                  ),
                ],
                selected: {formState.accessType},
                onSelectionChanged: (selection) => form.setAccessType(selection.first),
              ),
              if (formState.accessType == RoomAccessType.password) ...[
                const SizedBox(height: 16),
                TextFormField(
                  controller: form.passwordController,
                  decoration: const InputDecoration(labelText: 'Room password'),
                  obscureText: true,
                  validator: (v) => Validators.roomPassword(v, required: true),
                ),
              ],
              const SizedBox(height: 16),
              Text('Max participants: ${formState.maxParticipants.round()}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              Slider(
                value: formState.maxParticipants,
                min: 2,
                max: 50,
                divisions: 48,
                label: formState.maxParticipants.round().toString(),
                onChanged: form.setMaxParticipants,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(onPressed: () => _submit(context, ref), child: const Text('Create')),
      ],
    );
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR CREATE_ROOM_DIALOG:
// 1. Add a "schedule for later" toggle (date/time picker) so hosts can pre-create
//    rooms for future meetings instead of always creating an immediately-live room.
// PRIORITY: Low
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: Medium
