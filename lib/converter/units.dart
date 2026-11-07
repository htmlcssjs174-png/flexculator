import 'package:flutter/material.dart';

/// A unit is converted through its category's base unit.
class Unit {
  const Unit(this.name, this.symbol, double factor)
      : _factor = factor,
        _toBase = null,
        _fromBase = null;

  /// For non-linear units such as temperature.
  const Unit.custom(this.name, this.symbol,
      {required double Function(double) toBase,
      required double Function(double) fromBase})
      : _factor = 1,
        _toBase = toBase,
        _fromBase = fromBase;

  final String name;
  final String symbol;
  final double _factor; // how many base units one of this unit is
  final double Function(double)? _toBase;
  final double Function(double)? _fromBase;

  double toBase(double v) => _toBase?.call(v) ?? v * _factor;
  double fromBase(double v) => _fromBase?.call(v) ?? v / _factor;
}

class UnitCategory {
  const UnitCategory(this.name, this.icon, this.units,
      {this.defaultFrom = 0, this.defaultTo = 1, this.allowNegative = false});

  final String name;
  final IconData icon;
  final List<Unit> units;
  final int defaultFrom;
  final int defaultTo;
  final bool allowNegative;

  double convert(double value, Unit from, Unit to) => to.fromBase(from.toBase(value));
}

// Temperature: base unit is Celsius.
double _fToC(double f) => (f - 32) * 5 / 9;
double _cToF(double c) => c * 9 / 5 + 32;

final unitCategories = <UnitCategory>[
  UnitCategory(
    'Temperature',
    Icons.thermostat,
    [
      Unit.custom('Celsius', '°C', toBase: (v) => v, fromBase: (v) => v),
      Unit.custom('Fahrenheit', '°F', toBase: _fToC, fromBase: _cToF),
      Unit.custom('Kelvin', 'K', toBase: (v) => v - 273.15, fromBase: (v) => v + 273.15),
      Unit.custom('Rankine', '°R',
          toBase: (v) => (v - 491.67) * 5 / 9, fromBase: (v) => (v + 273.15) * 9 / 5),
    ],
    allowNegative: true,
  ),
  const UnitCategory('Length', Icons.straighten, [
    Unit('Meter', 'm', 1),
    Unit('Kilometer', 'km', 1000),
    Unit('Centimeter', 'cm', 0.01),
    Unit('Millimeter', 'mm', 0.001),
    Unit('Micrometer', 'µm', 1e-6),
    Unit('Mile', 'mi', 1609.344),
    Unit('Yard', 'yd', 0.9144),
    Unit('Foot', 'ft', 0.3048),
    Unit('Inch', 'in', 0.0254),
    Unit('Nautical mile', 'nmi', 1852),
  ], defaultFrom: 1, defaultTo: 5),
  const UnitCategory('Weight', Icons.scale, [
    Unit('Kilogram', 'kg', 1),
    Unit('Gram', 'g', 0.001),
    Unit('Milligram', 'mg', 1e-6),
    Unit('Tonne', 't', 1000),
    Unit('Pound', 'lb', 0.45359237),
    Unit('Ounce', 'oz', 0.028349523125),
    Unit('Stone', 'st', 6.35029318),
  ], defaultTo: 4),
  const UnitCategory('Area', Icons.crop_square, [
    Unit('Square meter', 'm²', 1),
    Unit('Square kilometer', 'km²', 1e6),
    Unit('Square centimeter', 'cm²', 1e-4),
    Unit('Hectare', 'ha', 1e4),
    Unit('Acre', 'ac', 4046.8564224),
    Unit('Square mile', 'mi²', 2589988.110336),
    Unit('Square yard', 'yd²', 0.83612736),
    Unit('Square foot', 'ft²', 0.09290304),
    Unit('Square inch', 'in²', 0.00064516),
  ], defaultTo: 7),
  const UnitCategory('Volume', Icons.local_drink_outlined, [
    Unit('Liter', 'L', 1),
    Unit('Milliliter', 'mL', 0.001),
    Unit('Cubic meter', 'm³', 1000),
    Unit('Gallon (US)', 'gal', 3.785411784),
    Unit('Gallon (UK)', 'gal UK', 4.54609),
    Unit('Quart (US)', 'qt', 0.946352946),
    Unit('Pint (US)', 'pt', 0.473176473),
    Unit('Cup (US)', 'cup', 0.2365882365),
    Unit('Fluid ounce (US)', 'fl oz', 0.0295735295625),
    Unit('Tablespoon (US)', 'tbsp', 0.01478676478125),
    Unit('Teaspoon (US)', 'tsp', 0.00492892159375),
  ], defaultTo: 3),
  const UnitCategory('Speed', Icons.speed, [
    Unit('Kilometer/hour', 'km/h', 1 / 3.6),
    Unit('Meter/second', 'm/s', 1),
    Unit('Mile/hour', 'mph', 0.44704),
    Unit('Foot/second', 'ft/s', 0.3048),
    Unit('Knot', 'kn', 1852 / 3600),
  ], defaultTo: 2),
  const UnitCategory('Time', Icons.schedule, [
    Unit('Second', 's', 1),
    Unit('Millisecond', 'ms', 0.001),
    Unit('Minute', 'min', 60),
    Unit('Hour', 'h', 3600),
    Unit('Day', 'd', 86400),
    Unit('Week', 'wk', 604800),
    Unit('Month (avg)', 'mo', 2629746),
    Unit('Year (avg)', 'yr', 31556952),
  ], defaultFrom: 3, defaultTo: 2),
  const UnitCategory('Data', Icons.sd_storage_outlined, [
    Unit('Byte', 'B', 1),
    Unit('Bit', 'bit', 0.125),
    Unit('Kilobyte', 'KB', 1000),
    Unit('Megabyte', 'MB', 1e6),
    Unit('Gigabyte', 'GB', 1e9),
    Unit('Terabyte', 'TB', 1e12),
    Unit('Kibibyte', 'KiB', 1024),
    Unit('Mebibyte', 'MiB', 1048576),
    Unit('Gibibyte', 'GiB', 1073741824),
  ], defaultFrom: 4, defaultTo: 3),
  const UnitCategory('Pressure', Icons.compress, [
    Unit('Pascal', 'Pa', 1),
    Unit('Kilopascal', 'kPa', 1000),
    Unit('Bar', 'bar', 1e5),
    Unit('Atmosphere', 'atm', 101325),
    Unit('PSI', 'psi', 6894.757293168),
    Unit('mm of mercury', 'mmHg', 133.322387415),
  ], defaultFrom: 4, defaultTo: 2),
  const UnitCategory('Energy', Icons.bolt, [
    Unit('Joule', 'J', 1),
    Unit('Kilojoule', 'kJ', 1000),
    Unit('Calorie', 'cal', 4.184),
    Unit('Kilocalorie', 'kcal', 4184),
    Unit('Watt hour', 'Wh', 3600),
    Unit('Kilowatt hour', 'kWh', 3.6e6),
  ], defaultFrom: 3, defaultTo: 1),
  const UnitCategory('Angle', Icons.architecture, [
    Unit('Degree', '°', 1),
    Unit('Radian', 'rad', 57.29577951308232),
    Unit('Gradian', 'grad', 0.9),
    Unit('Turn', 'turn', 360),
  ], allowNegative: true),
];
