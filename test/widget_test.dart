import 'package:flutter_test/flutter_test.dart';
import 'package:warung_dika/core/format.dart';
import 'package:warung_dika/models/models.dart';
import 'package:warung_dika/ui/widgets/common.dart';

void main() {
  group('Hitung untung telur', () {
    // 1 peti isi 100 butir = Rp 200.000 → modal Rp 2.000 / butir
    final telur = Produk(
      nama: 'Telur',
      satuanDasar: 'butir',
      stok: 100,
      modalPerDasar: 200000 / 100,
      dibuat: DateTime(2026),
      diubah: DateTime(2026),
      satuan: const [
        SatuanProduk(nama: '1 Butir', isi: 1, hargaJual: 3000),
        SatuanProduk(nama: '½ Kg', isi: 8, hargaJual: 16500),
        SatuanProduk(nama: '1 Kg', isi: 16, hargaJual: 32500),
      ],
    );

    test('untung per satuan jual', () {
      expect(telur.untungUntuk(telur.satuan[0]), 1000);
      expect(telur.untungUntuk(telur.satuan[1]), 500);
      expect(telur.untungUntuk(telur.satuan[2]), 500);
    });

    test('modal per satuan jual', () {
      expect(telur.modalUntuk(telur.satuan[1]), 16000);
      expect(telur.modalUntuk(telur.satuan[2]), 32000);
    });
  });

  test('parse angka gaya Indonesia', () {
    expect(parseAngka('200.000'), 200000);
    expect(parseAngka('2,5'), 2.5);
    expect(parseAngka('0.5'), 0.5);
    expect(parseAngka('1.500.000'), 1500000);
  });

  group('Kemasan bertingkat (kopi)', () {
    // 1 Renceng = 12 sachet, 1 Dus = 10 Renceng
    const kemasan = [Kemasan('Renceng', 12), Kemasan('Dus', 10)];
    final kopi = Produk(
      nama: 'Kopi',
      satuanDasar: 'sachet',
      kemasan: kemasan,
      modalPerDasar: 156000 / 120,
      dibuat: DateTime(2026),
      diubah: DateTime(2026),
    );

    test('isi dihitung berantai', () {
      expect(Kemasan.keDasar(kemasan, 0), 12);
      expect(Kemasan.keDasar(kemasan, 1), 120);
      expect(kopi.modalPerDasar, 1300);
    });

    test('stok diuraikan ke kemasan', () {
      expect(kopi.urai(245), '2 Dus · 5 sachet');
      expect(kopi.urai(150), '1 Dus · 2 Renceng · 6 sachet');
      expect(kopi.urai(12), '1 Renceng');
      expect(kopi.urai(0), isNull);
    });

    test('sisa pecahan memakai koma (format Indonesia)', () {
      final gula = Produk(
        nama: 'Gula',
        satuanDasar: 'kg',
        kemasan: const [Kemasan('Karung', 50)],
        dibuat: DateTime(2026),
        diubah: DateTime(2026),
      );
      expect(gula.urai(46.5), '46,5 kg');
      expect(gula.urai(51.25), '1 Karung · 1,25 kg');
    });

    test('simpan & baca JSON kemasan', () {
      expect(Kemasan.decode(Kemasan.encode(kemasan)).map((e) => '${e.nama}:${e.isi}'), ['Renceng:12.0', 'Dus:10.0']);
      expect(Kemasan.encode(const []), isNull);
    });
  });

  test('pemisah ribuan saat mengetik', () {
    String f(String t) => RibuanFormatter().formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: t)).text;
    expect(f('156000'), '156.000');
    expect(f('1500000'), '1.500.000');
    expect(f('950'), '950');
    expect(parseAngka(f('156000')), 156000);
  });
}
