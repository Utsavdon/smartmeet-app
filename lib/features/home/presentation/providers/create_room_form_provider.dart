import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../config/constants.dart';

class CreateRoomFormState {
  CreateRoomFormState({
    this.accessType = RoomAccessType.public,
    double? maxParticipants,
  }) : maxParticipants = maxParticipants ?? AppConstants.defaultMaxParticipants.toDouble();

  final RoomAccessType accessType;
  final double maxParticipants;

  CreateRoomFormState copyWith({RoomAccessType? accessType, double? maxParticipants}) {
    return CreateRoomFormState(
      accessType: accessType ?? this.accessType,
      maxParticipants: maxParticipants ?? this.maxParticipants,
    );
  }
}

/// Owns CreateRoomDialog's form controllers/key so the dialog can be a
/// stateless `ConsumerWidget`. Scoped `.autoDispose` — created when the
/// dialog opens (first watched), disposed when it closes (last watcher
/// leaves the tree), mirroring `State.dispose()` timing exactly.
class CreateRoomFormNotifier extends StateNotifier<CreateRoomFormState> {
  CreateRoomFormNotifier() : super(CreateRoomFormState());

  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final passwordController = TextEditingController();

  void setAccessType(RoomAccessType accessType) {
    state = state.copyWith(accessType: accessType);
  }

  void setMaxParticipants(double value) {
    state = state.copyWith(maxParticipants: value);
  }

  @override
  void dispose() {
    nameController.dispose();
    passwordController.dispose();
    super.dispose();
  }
}

final createRoomFormProvider = StateNotifierProvider.autoDispose<CreateRoomFormNotifier, CreateRoomFormState>(
  (ref) => CreateRoomFormNotifier(),
);
