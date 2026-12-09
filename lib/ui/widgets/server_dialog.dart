import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../services/api_client.dart';
import '../../services/warung_api.dart';
import 'common.dart';

/// Atur alamat REST API (XAMPP) + tes koneksi.
///  - Emulator Android : http://10.0.2.2/warung_dika_api
///  - HP asli          : http://IP-laptop/warung_dika_api (HP & laptop satu Wi-Fi)
Future<bool> showServerDialog(BuildContext context) async {
  final c = TextEditingController(text: ApiClient.instance.baseUrl);
  String? hasil;
  bool ok = false;
  bool mengetes = false;

  final simpan = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        Future<void> tes() async {
          set(() {
            mengetes = true;
            hasil = null;
          });
          final lama = ApiClient.instance.baseUrl;
          await ApiClient.instance.setBaseUrl(c.text);
          try {
            await WarungApi.instance.cekServer();
            ok = true;
            hasil = 'Terhubung ke server & database warung_dika';
          } on ApiException catch (e) {
            ok = false;
            hasil = e.message;
            await ApiClient.instance.setBaseUrl(lama);
          }
          set(() => mengetes = false);
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconBadge(Icons.dns_rounded, color: ctx.cs.primary, size: 44),
              const SizedBox(width: 12),
              Expanded(child: Text('Alamat server', style: ctx.tt.titleLarge)),
            ]),
            const SizedBox(height: 12),
            Text(
              'Data warung disimpan di MySQL (XAMPP) lewat API PHP.\n'
              '• Emulator: http://10.0.2.2/warung_dika_api\n'
              '• HP asli: http://IP-laptop/warung_dika_api (satu Wi-Fi)',
              style: ctx.tt.bodySmall?.copyWith(height: 1.5),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: c,
              keyboardType: TextInputType.url,
              style: ctx.tt.titleSmall,
              decoration: InputDecoration(
                labelText: 'Alamat API',
                suffixIcon: IconButton(
                  tooltip: 'Kembalikan bawaan',
                  icon: const Icon(Icons.restart_alt_rounded),
                  onPressed: () => set(() => c.text = ApiClient.alamatBawaan),
                ),
              ),
            ),
            if (hasil != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ok ? ctx.pal.profitSoft : ctx.pal.lossSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(children: [
                  Icon(ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                      color: ok ? ctx.pal.profit : ctx.pal.loss),
                  const SizedBox(width: 10),
                  Expanded(child: Text(hasil!, style: ctx.tt.bodyMedium)),
                ]),
              ),
            ],
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: mengetes ? null : tes,
                  icon: mengetes
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.wifi_tethering_rounded),
                  label: const Text('Tes koneksi'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () async {
                    await ApiClient.instance.setBaseUrl(c.text);
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  },
                  child: const Text('Simpan'),
                ),
              ),
            ]),
          ]),
        );
      },
    ),
  );
  if (simpan == true && context.mounted) showSnack(context, 'Alamat server disimpan');
  return simpan == true;
}
