import 'package:flutter/material.dart';

import '../../core/theme.dart';

enum Periode {
  hariIni('Hari ini'),
  kemarin('Kemarin'),
  tujuhHari('7 hari'),
  tigaPuluhHari('30 hari'),
  semua('Semua');

  final String label;
  const Periode(this.label);

  (DateTime?, DateTime?) get rentang {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final besok = today.add(const Duration(days: 1));
    return switch (this) {
      Periode.hariIni => (today, besok),
      Periode.kemarin => (today.subtract(const Duration(days: 1)), today),
      Periode.tujuhHari => (today.subtract(const Duration(days: 6)), besok),
      Periode.tigaPuluhHari => (today.subtract(const Duration(days: 29)), besok),
      Periode.semua => (null, null),
    };
  }
}

class PeriodeChips extends StatelessWidget {
  final Periode value;
  final ValueChanged<Periode> onChanged;
  final EdgeInsets padding;
  const PeriodeChips({super.key, required this.value, required this.onChanged, this.padding = EdgeInsets.zero});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(children: [
        for (final p in Periode.values)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(p.label),
              selected: p == value,
              onSelected: (_) => onChanged(p),
              selectedColor: context.cs.primary,
              labelStyle: context.tt.labelLarge?.copyWith(
                fontSize: 14,
                color: p == value ? Colors.white : context.cs.onSurface,
              ),
              side: BorderSide(color: p == value ? Colors.transparent : context.pal.border),
              backgroundColor: context.cs.surface,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            ),
          ),
      ]),
    );
  }
}
