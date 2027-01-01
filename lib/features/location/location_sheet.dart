import 'dart:math' as math;

import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/models/location_model.dart';
import 'package:custom_craft/models/places.dart';
import 'package:custom_craft/services/device_location.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Lets the user choose a country and a city, and remembers them. Gives the
/// place, or null when nothing was chosen.
Future<UserPlace?> chooseLocation(BuildContext context) =>
    showModalBottomSheet<UserPlace>(
      context: context,
      isScrollControlled: true,
      clipBehavior: Clip.antiAlias,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) =>
          const FractionallySizedBox(heightFactor: 0.88, child: _Location()),
    );

class _Location extends StatefulWidget {
  const _Location();

  @override
  State<_Location> createState() => _LocationState();
}

class _LocationState extends State<_Location> {
  final _search = TextEditingController();
  Places? _places;
  bool _hasFailed = false;

  /// Null while the country is being chosen.
  Country? _country;
  bool _isLocating = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _hasFailed = false);
    try {
      final places = await Places.load();
      if (!mounted) return;
      final code = context.read<LocationModel>().place?.countryCode ??
          View.of(context).platformDispatcher.locale.countryCode;
      setState(() {
        _places = places;
        _country = places.country(code);
      });
    } catch (error) {
      debugPrint('Could not load the places: $error');
      if (mounted) setState(() => _hasFailed = true);
    }
  }

  Future<void> _locate() async {
    setState(() {
      _isLocating = true;
      _problem = null;
    });
    try {
      final (latitude, longitude) = await context.read<DeviceLocation>().find();
      if (!mounted) return;
      final (country, city) = _places!.nearest(latitude, longitude)!;
      _choose(
        UserPlace.at(country, city),
        position: (latitude, longitude),
      );
    } on LocationException catch (error) {
      if (mounted) setState(() => _problem = error.message);
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _choose(UserPlace place, {(double, double)? position}) {
    context.read<LocationModel>().choose(place, position: position);
    Navigator.pop(context, place);
  }

  void _show(Country? country) => setState(() {
        _country = country;
        _search.clear();
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const ToolAppBar(title: 'Your location'),
      body: switch (_places) {
        final places? => _page(places),
        null when _hasFailed => Center(
            child: OutlinedButton(
              onPressed: _load,
              child: const Text('Load the cities again'),
            ),
          ),
        null => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Widget _page(Places places) {
    final country = _country;
    final words = _plain(_search.text);
    bool fits(String name) => _plain(name).contains(words);
    final rows = <Widget>[
      if (country == null)
        for (final country in places.countries)
          if (fits(country.name))
            ListTile(
              title: Text(country.name),
              onTap: () => _show(country),
            ),
      if (country != null) ...[
        for (final city in country.cities)
          if (fits(city.name))
            ListTile(
              title: Text(city.name),
              onTap: () => _choose(UserPlace.at(country, city)),
            ),
        if (_search.text.trim().isNotEmpty &&
            !country.cities.any((city) => _plain(city.name) == words))
          ListTile(
            leading: const Icon(Icons.add_location_alt_outlined),
            title: Text('Use “${_search.text.trim()}”'),
            onTap: () => _choose(
              UserPlace(
                countryCode: country.code,
                countryName: country.name,
                currency: country.currency,
                city: _search.text.trim(),
              ),
            ),
          ),
      ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gaps.m, Gaps.s, Gaps.m, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton.icon(
                onPressed: _isLocating ? null : _locate,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(64, 48),
                ),
                icon: _isLocating
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location_rounded, size: 20),
                label: Text(
                  _isLocating ? 'Finding your city…' : 'Use my location',
                ),
              ),
              const SizedBox(height: Gaps.s),
              Text(
                _problem ??
                    'Only your city is kept, on this device. Your exact '
                        'location is not sent to us.',
                style: _problem == null
                    ? AppTextStyles.small
                    : AppTextStyles.small.copyWith(color: AppColors.red),
              ),
              const SizedBox(height: Gaps.m),
              if (country != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gaps.s),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(country.name, style: AppTextStyles.label),
                      ),
                      TextButton(
                        onPressed: () => _show(null),
                        child: const Text('Change country'),
                      ),
                    ],
                  ),
                ),
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppColors.card,
                  hintText:
                      country == null ? 'Search a country' : 'Search a city',
                  prefixIcon: const Icon(Icons.search_rounded),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.divider),
                  ),
                ),
              ),
              const SizedBox(height: Gaps.s),
            ],
          ),
        ),
        Expanded(
          // List tiles draw their ink on the nearest material.
          child: Material(
            type: MaterialType.transparency,
            child: ListView.builder(
              padding: EdgeInsets.only(
                bottom: math.max(
                  Gaps.m,
                  MediaQuery.viewInsetsOf(context).bottom,
                ),
              ),
              itemCount: rows.length + 1,
              itemBuilder: (_, i) => i < rows.length
                  ? rows[i]
                  : const Padding(
                      padding: EdgeInsets.all(Gaps.m),
                      child: Text(
                        'Cities: GeoNames, CC BY 4.0',
                        style: AppTextStyles.small,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }

  static String _plain(String text) =>
      text.toLowerCase().replaceAll(RegExp(r"[\s'`’-]+"), ' ').trim();
}
