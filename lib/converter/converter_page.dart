import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../calculator/expression_engine.dart';
import 'units.dart';

/// Unit converter body (the Scaffold and Drawer come from the home shell).
class ConverterView extends StatefulWidget {
  const ConverterView({super.key});

  @override
  State<ConverterView> createState() => _ConverterViewState();
}

class _ConverterViewState extends State<ConverterView> {
  final _input = TextEditingController(text: '1');
  int _categoryIndex = 0;
  late int _from;
  late int _to;

  UnitCategory get _category => unitCategories[_categoryIndex];

  @override
  void initState() {
    super.initState();
    _selectCategory(0);
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _selectCategory(int i) {
    _categoryIndex = i;
    _from = _category.defaultFrom;
    _to = _category.defaultTo;
    if (!_category.allowNegative && _input.text.startsWith('-')) {
      _input.text = _input.text.substring(1);
    }
  }

  double? get _value => double.tryParse(_input.text.replaceAll(',', ''));

  String _convert(int toIndex) {
    final v = _value;
    if (v == null) return '—';
    final r = _category.convert(v, _category.units[_from], _category.units[toIndex]);
    return NumberFormatter.format(r);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final units = _category.units;

    return Column(
      children: [
        SizedBox(
          height: 56,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            scrollDirection: Axis.horizontal,
            itemCount: unitCategories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final c = unitCategories[i];
              return ChoiceChip(
                avatar: Icon(c.icon, size: 18),
                label: Text(c.name),
                selected: i == _categoryIndex,
                onSelected: (_) => setState(() => _selectCategory(i)),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Card(
            elevation: 0,
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _input,
                          onChanged: (_) => setState(() {}),
                          keyboardType: TextInputType.numberWithOptions(
                            decimal: true,
                            signed: _category.allowNegative,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              _category.allowNegative
                                  ? RegExp(r'^-?\d*\.?\d*')
                                  : RegExp(r'^\d*\.?\d*'),
                            ),
                          ],
                          style: theme.textTheme.headlineSmall,
                          decoration: const InputDecoration(
                            labelText: 'Value',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(flex: 4, child: _unitDropdown('From', _from, (i) => _from = i)),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: IconButton.filledTonal(
                      tooltip: 'Swap units',
                      icon: const Icon(Icons.swap_vert),
                      onPressed: () => setState(() {
                        final t = _from;
                        _from = _to;
                        _to = t;
                      }),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: GestureDetector(
                          onLongPress: () {
                            Clipboard.setData(ClipboardData(text: _convert(_to)));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Result copied')),
                            );
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Result',
                              border: OutlineInputBorder(),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _convert(_to),
                                style: theme.textTheme.headlineSmall
                                    ?.copyWith(color: scheme.primary, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(flex: 4, child: _unitDropdown('To', _to, (i) => _to = i)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'All ${_category.name.toLowerCase()} units',
              style: theme.textTheme.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 16),
            itemCount: units.length,
            itemBuilder: (context, i) => ListTile(
              dense: true,
              selected: i == _to,
              title: Text(units[i].name),
              trailing: Text(
                '${_convert(i)} ${units[i].symbol}',
                style: theme.textTheme.bodyLarge,
              ),
              onTap: () => setState(() => _to = i),
            ),
          ),
        ),
      ],
    );
  }

  Widget _unitDropdown(String label, int value, ValueChanged<int> onChanged) {
    final units = _category.units;
    return DropdownButtonFormField<int>(
      key: ValueKey('$label-$_categoryIndex-$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      items: [
        for (var i = 0; i < units.length; i++)
          DropdownMenuItem(
            value: i,
            child: Text('${units[i].name} (${units[i].symbol})', overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (i) {
        if (i != null) setState(() => onChanged(i));
      },
    );
  }
}
