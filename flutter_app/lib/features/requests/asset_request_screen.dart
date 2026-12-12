import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/dio_client.dart';
import '../home/home_extra_sections.dart';
import '../home/home_provider.dart';
import '../more/more_widgets.dart';
import 'models.dart';
import 'request_form_widgets.dart';
import 'requests_provider.dart';
import 'requests_repository.dart';

/// Request company-owned equipment (parity with mobile AssetRequestScreen).
class AssetRequestScreen extends ConsumerStatefulWidget {
  const AssetRequestScreen({super.key});

  @override
  ConsumerState<AssetRequestScreen> createState() => _AssetRequestScreenState();
}

class _AssetRequestScreenState extends ConsumerState<AssetRequestScreen> {
  final _reason = TextEditingController();
  AssetCategoryOption? _selected;
  bool _busy = false;
  String? _error;
  String? _reasonError;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _reasonError = null;
    });

    final selected = _selected;
    if (selected == null) {
      setState(() => _error = 'Choose what you need.');
      return;
    }
    if (_reason.text.trim().isEmpty) {
      setState(() => _reasonError = 'Say what it is for.');
      return;
    }

    final employeeId = ref.read(mobileHomeProvider).asData?.value.employeeId;
    if (employeeId == null) {
      setState(() => _error = 'Employee profile not loaded yet.');
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(requestsRepositoryProvider).createAssetRequest(
            categoryId: selected.id,
            description: _reason.text.trim(),
            employeeId: employeeId,
          );
      invalidateRequests(ref);
      if (!mounted) return;
      showSnack(context, 'Asset request sent');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = userFacingError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(assetCategoriesProvider);

    return Scaffold(
      backgroundColor: homeCanvas,
      appBar: AppBar(
        backgroundColor: homeSurfaceFill,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
        ),
        title: const Text(
          'Request an asset',
          style: TextStyle(
            color: homeBlack,
            fontWeight: FontWeight.w700,
            fontSize: 17,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          if (_error != null) ...[
            _ErrorBanner(message: _error!),
            const SizedBox(height: 14),
          ],
          const Text(
            'CATEGORY',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: homeGrey,
            ),
          ),
          const SizedBox(height: 10),
          categories.when(
            data: (list) {
              if (list.isEmpty) {
                return const Text(
                  'No asset categories are configured.',
                  style: TextStyle(color: homeGrey, fontWeight: FontWeight.w500),
                );
              }
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final category in list)
                    _CategoryChip(
                      category: category,
                      selected: _selected?.id == category.id,
                      onTap: () => setState(() => _selected = category),
                    ),
                ],
              );
            },
            error: (e, _) => Text(
              userFacingError(e),
              style: const TextStyle(
                color: homeRed,
                fontWeight: FontWeight.w600,
              ),
            ),
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          ),
          if (_selected != null) ...[
            const SizedBox(height: 10),
            Text(
              _selected!.available > 0
                  ? 'In stock · ${_selected!.available} available'
                  : 'None currently in stock — the request still reaches IT '
                      'for the next order.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _selected!.available > 0 ? homeGreenDeep : homeAmber,
              ),
            ),
          ],
          const SizedBox(height: 18),
          RequestInsetTextField(
            label: 'Justification',
            controller: _reason,
            hintText: 'What is it for?',
            errorText: _reasonError,
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: _busy ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: homePrimary,
                foregroundColor: homeOnPrimary,
                disabledBackgroundColor: homePrimary.withValues(alpha: 0.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                _busy ? 'Sending…' : 'Send request',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final AssetCategoryOption category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? homePrimarySoft : homeSurfaceFill,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? homePrimary : homeLine),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              category.name,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? homeOnPrimaryContainer : homeSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: homeRedSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: homeRed.withValues(alpha: 0.35)),
      ),
      child: Text(
        message,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          color: homeRed,
          fontSize: 13,
        ),
      ),
    );
  }
}
