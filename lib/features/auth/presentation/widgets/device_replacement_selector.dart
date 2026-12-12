import 'package:flutter/material.dart';

import '../../../../core/theme/tradex_design_system.dart';
import '../../domain/repositories/auth_repositories.dart';

class DeviceReplacementSelector extends StatelessWidget {
  const DeviceReplacementSelector({
    super.key,
    required this.devices,
    required this.selectedUuid,
    required this.onChanged,
  });

  final List<ReplaceableDevice> devices;
  final String? selectedUuid;
  final ValueChanged<String> onChanged;

  String _date(DateTime? value) {
    if (value == null) return 'Unknown';
    final local = value.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Choose the old device to replace',
        style: TextStyle(
          fontSize: 15 * TradeXTypography.scale,
          fontWeight: TradeXTypography.extraBold,
        ),
      ),
      const SizedBox(height: 8),
      for (final device in devices)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            key: ValueKey('replace-device-${device.uuid}'),
            onTap: () => onChanged(device.uuid),
            leading: Icon(
              selectedUuid == device.uuid
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
            ),
            title: Text(
              device.deviceName ?? device.deviceModel ?? 'Mobile device',
              style: const TextStyle(fontWeight: TradeXTypography.bold),
            ),
            subtitle: Text(
              '${device.deviceModel ?? 'Unknown model'} • App ${device.appVersion ?? 'Unknown'}\n'
              'Registered ${_date(device.registeredAt)} • Last seen ${_date(device.lastSeenAt)}',
            ),
            isThreeLine: true,
          ),
        ),
    ],
  );
}
