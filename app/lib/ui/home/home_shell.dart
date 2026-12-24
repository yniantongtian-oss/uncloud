import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../controllers/devices_controller.dart';
import '../../controllers/library_controller.dart';
import '../../controllers/transfer_controller.dart';
import '../../l10n/app_localizations.dart';
import '../../models/media_item.dart';
import '../../models/transfer_task.dart';
import '../../services/core_cli.dart';
import '../devices/devices_page.dart';
import '../pairing/pairing_page.dart';
import '../settings/settings_page.dart';
import '../timeline/timeline_page.dart';
import '../transfers/transfers_page.dart';

/// Main scaffold: bottom NavigationBar with Timeline / Devices / Transfers.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  Future<void> _sendFile(BuildContext context) async {
    final l10n = context.l10n;
    final peer = context.read<DevicesController>().primaryBackupTarget;
    if (peer == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.transfersNeedPeer)));
      return;
    }
    final file = await FilePicker.pickFile();
    if (!context.mounted) return;
    if (file == null || file.path == null) {
      if (file != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.transfersPickFailed)));
      }
      return;
    }
    final size = await file.length();
    if (!context.mounted) return;
    if (size == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.transfersPickFailed)));
      return;
    }
    final core = context.read<CoreCli?>();
    if (core != null && (file.path == null || file.path!.isEmpty)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.transfersPickFailed)));
      return;
    }
    final String hash;
    try {
      final digest = await sha256.bind(file.readAsByteStream()).first;
      hash = digest.toString();
    } on Object {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.transfersPickFailed)));
      return;
    }
    if (!context.mounted) return;
    final item = MediaItem(
      id: hash,
      path: file.path ?? file.name,
      type: mediaTypeForName(file.name),
      sizeBytes: size,
      createdAt: DateTime.now(),
      contentHash: hash,
    );
    await context.read<LibraryController>().upsert(item);
    if (!context.mounted) return;
    context.read<TransferController>().enqueue(
      fileName: file.name,
      totalBytes: size,
      direction: TransferDirection.send,
      peerName: peer.name,
      peerAddress: '${peer.host}:${peer.port}',
      peerId: peer.deviceId,
      filePath: file.path,
      libraryItemId: item.id,
    );
    setState(() => _index = 2);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final titles = [l10n.timelineTitle, l10n.devicesTitle, l10n.transfersTitle];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_index]),
        actions: [
          IconButton(
            tooltip: l10n.settingsTitle,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: const [TimelinePage(), DevicesPage(), TransfersPage()],
      ),
      floatingActionButton: _index == 2
          ? FloatingActionButton.extended(
              onPressed: () => _sendFile(context),
              icon: const Icon(Icons.upload_file),
              label: Text(l10n.transfersSendFile),
            )
          : _index == 1
          ? FloatingActionButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PairingPage()),
              ),
              tooltip: l10n.devicesPairCta,
              child: const Icon(Icons.qr_code_2),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.photo_library_outlined),
            selectedIcon: const Icon(Icons.photo_library),
            label: l10n.navTimeline,
          ),
          NavigationDestination(
            icon: const Icon(Icons.devices_outlined),
            selectedIcon: const Icon(Icons.devices),
            label: l10n.navDevices,
          ),
          NavigationDestination(
            icon: const Icon(Icons.swap_vert_outlined),
            selectedIcon: const Icon(Icons.swap_vert),
            label: l10n.navTransfers,
          ),
        ],
      ),
    );
  }
}
