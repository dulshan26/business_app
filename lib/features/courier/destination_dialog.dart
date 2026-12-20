import 'package:flutter/material.dart';
import 'package:own/core/loading.dart';
import 'package:own/core/save.dart';
import 'package:own/features/courier/curfox_api.dart';

typedef CourierDestination = ({String city, String state});

/// Asks where a parcel goes. Returns null when cancelled.
Future<CourierDestination?> showDestinationDialog(
  BuildContext context, {
  String? city,
}) => showDialog<CourierDestination>(
  context: context,
  builder: (_) => _DestinationDialog(initialCity: city),
);

class _DestinationDialog extends StatefulWidget {
  final String? initialCity;

  const _DestinationDialog({this.initialCity});

  @override
  State<_DestinationDialog> createState() => _DestinationDialogState();
}

class _DestinationDialogState extends State<_DestinationDialog> {
  List<CourierDestination> _cities = const [];
  String? _state;
  String? _city;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final cities = [
        for (final city in await CurfoxApi.cities())
          (
            city: city['name']?.toString() ?? '',
            state: city['state_name']?.toString() ?? '',
          ),
      ].where((place) => place.city.isNotEmpty && place.state.isNotEmpty);
      if (cities.isEmpty) throw StateError('The courier sent no cities.');

      final wanted = widget.initialCity?.toLowerCase();
      final match = cities
          .where((place) => place.city.toLowerCase() == wanted)
          .firstOrNull;
      if (!mounted) return;
      setState(() {
        _cities = cities.toList();
        _city = match?.city;
        _state = match?.state;
      });
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    }
  }

  List<String> _sorted(Iterable<String> names) =>
      names.toSet().toList()..sort();

  @override
  Widget build(BuildContext context) {
    final city = _city;
    final state = _state;
    return AlertDialog(
      scrollable: true,
      title: const Text('Select courier destination'),
      content: SizedBox(
        width: 360,
        child: AnimatedSize(
          duration: const Duration(milliseconds: 180),
          child: _error != null
              ? LoadError(message: _error!, onRetry: _load)
              : _cities.isEmpty
              ? const SizedBox(height: 150, child: Loading())
              : _fields(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: city == null || state == null
              ? null
              : () => Navigator.of(context).pop((city: city, state: state)),
          child: const Text('Create courier'),
        ),
      ],
    );
  }

  Widget _fields() {
    final states = _sorted(_cities.map((place) => place.state));
    final cities = _sorted(
      _cities
          .where((place) => place.state == _state)
          .map((place) => place.city),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _state,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'State'),
          items: [
            for (final name in states)
              DropdownMenuItem(value: name, child: Text(name)),
          ],
          onChanged: (name) => setState(() {
            _state = name;
            _city = null;
          }),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          // A new key per state clears the previous city.
          key: ValueKey(_state),
          initialValue: _city,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'City'),
          items: [
            for (final name in cities)
              DropdownMenuItem(value: name, child: Text(name)),
          ],
          onChanged: (name) => setState(() => _city = name),
        ),
      ],
    );
  }
}
