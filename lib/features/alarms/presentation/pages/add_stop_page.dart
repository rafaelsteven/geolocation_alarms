import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/entities/alarm_stop.dart';
import '../providers/edit_alarm_provider.dart';

const _uuid = Uuid();

class AddStopPage extends ConsumerStatefulWidget {
  /// Null = add new stop; non-null = edit existing stop.
  final AlarmStop? existingStop;

  const AddStopPage({super.key, this.existingStop});

  @override
  ConsumerState<AddStopPage> createState() => _AddStopPageState();
}

class _AddStopPageState extends ConsumerState<AddStopPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  bool _loadingLocation = false;

  @override
  void initState() {
    super.initState();
    final s = widget.existingStop;
    _nameCtrl = TextEditingController(text: s?.name ?? '');
    _latCtrl = TextEditingController(
        text: s != null ? s.lat.toStringAsFixed(6) : '');
    _lngCtrl = TextEditingController(
        text: s != null ? s.lng.toStringAsFixed(6) : '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _loadingLocation = true);
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      );
      _latCtrl.text = pos.latitude.toStringAsFixed(6);
      _lngCtrl.text = pos.longitude.toStringAsFixed(6);
      if (_nameCtrl.text.isEmpty) {
        _nameCtrl.text =
            '${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}';
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not get location: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingLocation = false);
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final stop = AlarmStop(
      id: widget.existingStop?.id ?? _uuid.v4(),
      name: _nameCtrl.text.trim(),
      lat: double.parse(_latCtrl.text.trim()),
      lng: double.parse(_lngCtrl.text.trim()),
    );

    final notifier = ref.read(editAlarmProvider.notifier);
    if (widget.existingStop != null) {
      notifier.updateStop(stop);
    } else {
      notifier.addStop(stop);
    }

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: Text(
          widget.existingStop == null ? 'Add Stop' : 'Edit Stop',
          style: const TextStyle(
              fontWeight: FontWeight.w700, fontSize: 17, color: Colors.black),
        ),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.black),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ── Use current location button ─────────────────────────────
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _loadingLocation ? null : _useCurrentLocation,
                icon: _loadingLocation
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.my_location_rounded,
                        color: AppColors.primary),
                label: const Text('Use current location',
                    style: TextStyle(
                        color: AppColors.primary, fontWeight: FontWeight.w600)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),

            const SizedBox(height: 16),
            const _Divider(label: 'or enter manually'),
            const SizedBox(height: 16),

            // ── Name field ──────────────────────────────────────────────
            _InputCard(
              child: TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Stop name / address',
                  hintText: 'e.g. Central Station',
                  border: InputBorder.none,
                  prefixIcon: Icon(Icons.label_outline_rounded,
                      color: AppColors.primary),
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Name is required' : null,
                textInputAction: TextInputAction.next,
              ),
            ),

            const SizedBox(height: 12),

            // ── Lat / Lng fields ─────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: _InputCard(
                    child: TextFormField(
                      controller: _latCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true, signed: true),
                      decoration: const InputDecoration(
                        labelText: 'Latitude',
                        hintText: '-90 to 90',
                        border: InputBorder.none,
                        prefixIcon: Icon(Icons.north_rounded,
                            color: AppColors.primary, size: 18),
                      ),
                      validator: (v) {
                        final d = double.tryParse(v ?? '');
                        if (d == null) return 'Invalid';
                        if (d < -90 || d > 90) return 'Out of range';
                        return null;
                      },
                      textInputAction: TextInputAction.next,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _InputCard(
                    child: TextFormField(
                      controller: _lngCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true, signed: true),
                      decoration: const InputDecoration(
                        labelText: 'Longitude',
                        hintText: '-180 to 180',
                        border: InputBorder.none,
                        prefixIcon: Icon(Icons.east_rounded,
                            color: AppColors.primary, size: 18),
                      ),
                      validator: (v) {
                        final d = double.tryParse(v ?? '');
                        if (d == null) return 'Invalid';
                        if (d < -180 || d > 180) return 'Out of range';
                        return null;
                      },
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _save(),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 32),

            // ── Save button ─────────────────────────────────────────────
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                child: Text(
                  widget.existingStop == null ? 'Add Stop' : 'Save Stop',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Local widgets ─────────────────────────────────────────────────────────────

class _InputCard extends StatelessWidget {
  final Widget child;

  const _InputCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2))
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: child,
    );
  }
}

class _Divider extends StatelessWidget {
  final String label;

  const _Divider({required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Divider(color: Colors.grey.shade300)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(label,
              style: TextStyle(
                  color: Colors.grey.shade500,
                  fontSize: 12,
                  fontWeight: FontWeight.w500)),
        ),
        Expanded(child: Divider(color: Colors.grey.shade300)),
      ],
    );
  }
}
