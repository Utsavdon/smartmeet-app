import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/connection_manager.dart';
import '../../../../core/providers/service_providers.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../services/connection_service.dart';

/// Diagnostic screen showing live signaling-connection health: current
/// [ConnectionStatus], network type (Wi-Fi/cellular/offline), and a manual
/// "reconnect now" action. Useful both as a user-facing troubleshooting
/// screen and during development.
class ConnectionStatusScreen extends ConsumerWidget {
  const ConnectionStatusScreen({super.key});

  Color _statusColor(BuildContext context, ConnectionStatus status) {
    return switch (status) {
      ConnectionStatus.connected => Colors.green,
      ConnectionStatus.connecting => Colors.blue,
      ConnectionStatus.reconnecting => Colors.orange,
      ConnectionStatus.disconnected => Colors.grey,
      ConnectionStatus.failed => Colors.red,
    };
  }

  IconData _statusIcon(ConnectionStatus status) {
    return switch (status) {
      ConnectionStatus.connected => Icons.check_circle,
      ConnectionStatus.connecting => Icons.sync,
      ConnectionStatus.reconnecting => Icons.sync_problem,
      ConnectionStatus.disconnected => Icons.wifi_off,
      ConnectionStatus.failed => Icons.error,
    };
  }

  String _statusLabel(ConnectionStatus status) {
    return switch (status) {
      ConnectionStatus.connected => 'Connected',
      ConnectionStatus.connecting => 'Connecting…',
      ConnectionStatus.reconnecting => 'Reconnecting…',
      ConnectionStatus.disconnected => 'Disconnected',
      ConnectionStatus.failed => 'Connection failed',
    };
  }

  String _networkLabel(NetworkType type) {
    return switch (type) {
      NetworkType.wifi => 'Wi-Fi',
      NetworkType.cellular => 'Cellular',
      NetworkType.ethernet => 'Ethernet',
      NetworkType.none => 'Offline',
      NetworkType.other => 'Unknown',
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connectionService = ref.watch(connectionServiceProvider);
    final connectionManager = ref.watch(connectionManagerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Connection status')),
      body: StreamBuilder<ConnectionStatus>(
        stream: connectionService.onStatusChanged,
        initialData: connectionService.status,
        builder: (context, snapshot) {
          final status = snapshot.data ?? ConnectionStatus.disconnected;
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Center(
                child: Column(
                  children: [
                    Icon(_statusIcon(status), size: 72, color: _statusColor(context, status)),
                    const SizedBox(height: 16),
                    Text(
                      _statusLabel(status),
                      style: context.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _InfoRow(label: 'Network type', value: _networkLabel(connectionManager.current)),
                      const SizedBox(height: 8),
                      _InfoRow(
                        label: 'Suggested max bitrate',
                        value: '${connectionManager.suggestedMaxBitrateKbps} kbps',
                      ),
                      const SizedBox(height: 8),
                      _InfoRow(
                        label: 'Signaling socket',
                        value: connectionService.socketService.isConnected ? 'Online' : 'Offline',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (status == ConnectionStatus.disconnected || status == ConnectionStatus.failed)
                ElevatedButton.icon(
                  onPressed: connectionService.connect,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reconnect now'),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: context.textTheme.bodyMedium?.copyWith(color: context.colors.outline)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR CONNECTION_STATUS_SCREEN:
// 1. Add a rolling latency/packet-loss sparkline (reusing metrics_provider's data
//    during an active call) so users can see *why* quality is degraded, not just
//    binary connected/disconnected.
// PRIORITY: Low
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: Low
