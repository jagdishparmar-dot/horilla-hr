import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/theme.dart';
import 'document_picker.dart';
import 'documents_models.dart';
import 'documents_repository.dart';
import 'more_widgets.dart';

const _tint = Color(0xFF0EA5E9);
const _action = AppColors.navBlue;

/// Smallest comfortable touch target.
const _minTap = 48.0;

/// Lets the user pick a source, opens the upload screen, and reports back.
///
/// Used by both the "Upload document" button on the empty state and the
/// floating button on the list. Returns whether a document was uploaded.
Future<bool> startDocumentUpload(BuildContext context, WidgetRef ref) async {
  final picked = await chooseDocument(context, ref);
  if (picked == null || !context.mounted) return false;
  final done = await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      builder: (_) => UploadDocumentScreen(initial: picked),
    ),
  );
  if (done == true && context.mounted) {
    showSnack(context, 'Document uploaded');
    return true;
  }
  return false;
}

/// Source sheet, then the system picker. Returns null when the user backs out
/// or the system refuses (that case is explained to them here).
Future<PickedDocument?> chooseDocument(
  BuildContext context,
  WidgetRef ref,
) async {
  final picker = ref.read(documentPickerProvider);
  final source = await showModalBottomSheet<DocumentSource>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _SourceSheet(
      canTakePhoto: picker.canTakePhoto,
      canChoosePhoto: picker.canChoosePhoto,
    ),
  );
  if (source == null || !context.mounted) return null;

  try {
    return await picker.pick(source);
  } on PickerPermissionDenied catch (e) {
    if (context.mounted) await _showPermissionDenied(context, e.source);
  } on PickerUnavailable catch (e) {
    if (context.mounted) {
      showSnack(
        context,
        e.source == DocumentSource.camera
            ? "This device doesn't have a camera available."
            : "Couldn't open the file picker.",
      );
    }
  } catch (_) {
    if (context.mounted) showSnack(context, "Couldn't open the file picker.");
  }
  return null;
}

Future<void> _showPermissionDenied(
  BuildContext context,
  DocumentSource source,
) {
  final camera = source == DocumentSource.camera;
  final canOpenSettings = defaultTargetPlatform == TargetPlatform.iOS;
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(camera ? 'Camera access is off' : 'Photo access is off'),
      content: Text(
        camera
            ? 'The camera is only used to take the photo you attach. Turn it '
                  'on in your device settings, or choose a file instead.'
            : 'Photos are only read when you pick one to attach. Turn access '
                  'on in your device settings, or choose a file instead.',
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(64, _minTap)),
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Not now'),
        ),
        if (canOpenSettings)
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(64, _minTap)),
            onPressed: () {
              Navigator.of(dialogContext).pop();
              openExternal(context, Uri.parse('app-settings:'));
            },
            child: const Text('Open settings'),
          ),
      ],
    ),
  );
}

class _SourceSheet extends StatelessWidget {
  const _SourceSheet({
    required this.canTakePhoto,
    required this.canChoosePhoto,
  });

  final bool canTakePhoto;
  final bool canChoosePhoto;

  @override
  Widget build(BuildContext context) {
    final options = <_SourceOption>[
      if (canTakePhoto)
        const _SourceOption(
          source: DocumentSource.camera,
          title: 'Take a photo',
          subtitle: 'Opens your camera. Only the photo you take is attached.',
          icon: HugeIcons.strokeRoundedCamera01,
          color: Color(0xFF22B8E8),
        ),
      if (canChoosePhoto)
        const _SourceOption(
          source: DocumentSource.gallery,
          title: 'Choose from photos',
          subtitle: 'Pick one image. The app sees only what you select.',
          icon: HugeIcons.strokeRoundedImage01,
          color: Color(0xFF8B5CF6),
        ),
      const _SourceOption(
        source: DocumentSource.file,
        title: 'Choose a file',
        subtitle: 'Browse files on this device or in your cloud storage.',
        icon: HugeIcons.strokeRoundedFolder01,
        color: _tint,
      ),
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD1D5DB),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: const Text(
                'Upload document',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Choose one file. Your device asks for access only if it needs it.',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            for (final option in options) ...[
              _SourceTile(
                option: option,
                onTap: () => Navigator.of(context).pop(option.source),
              ),
              const SizedBox(height: 10),
            ],
            SizedBox(
              width: double.infinity,
              child: TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(_minTap),
                  foregroundColor: AppColors.textPrimary,
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(
                  'Cancel',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceOption {
  const _SourceOption({
    required this.source,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final DocumentSource source;
  final String title;
  final String subtitle;
  final List<List<dynamic>> icon;
  final Color color;
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({required this.option, required this.onTap});

  final _SourceOption option;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${option.title}. ${option.subtitle}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: option.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  GradientIconTile(
                    icon: option.icon,
                    color: option.color,
                    size: 46,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          option.subtitle,
                          style: const TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 12.5,
                            height: 1.35,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Review the chosen file, name it, and send it.
///
/// Pops `true` once the document is created. The backend takes one file per
/// document, so this flow is single-file by design.
class UploadDocumentScreen extends ConsumerStatefulWidget {
  const UploadDocumentScreen({super.key, required this.initial});

  final PickedDocument initial;

  @override
  ConsumerState<UploadDocumentScreen> createState() =>
      _UploadDocumentScreenState();
}

class _UploadDocumentScreenState extends ConsumerState<UploadDocumentScreen> {
  final _title = TextEditingController();
  PickedDocument? _file;
  bool _titleEdited = false;
  UploadPhase _phase = UploadPhase.idle;
  double _fraction = 0;
  String? _error;
  bool _offline = false;
  CancelToken? _token;

  bool get _busy =>
      _phase == UploadPhase.preparing ||
      _phase == UploadPhase.uploading ||
      _phase == UploadPhase.processing;

  String? get _fileProblem {
    final file = _file;
    if (file == null) return null;
    return validateNewDocument(fileName: file.name, sizeBytes: file.sizeBytes);
  }

  bool get _canUpload =>
      !_busy &&
      _phase != UploadPhase.done &&
      _file != null &&
      _fileProblem == null &&
      validateDocumentTitle(_title.text) == null;

  @override
  void initState() {
    super.initState();
    _file = widget.initial;
    _title.text = _suggestedTitle(widget.initial);
  }

  @override
  void dispose() {
    // An upload nobody is watching any more should not keep running.
    _token?.cancel();
    _title.dispose();
    super.dispose();
  }

  String _suggestedTitle(PickedDocument file) => defaultDocumentTitle(
    file.name,
    isPhoto: file.source != DocumentSource.file,
  );

  Future<void> _replace() async {
    if (_busy) return;
    final picked = await chooseDocument(context, ref);
    if (picked == null || !mounted) return;
    setState(() {
      _file = picked;
      _phase = UploadPhase.idle;
      _error = null;
      _offline = false;
      if (!_titleEdited) _title.text = _suggestedTitle(picked);
    });
  }

  void _remove() {
    if (_busy) return;
    setState(() {
      _file = null;
      _phase = UploadPhase.idle;
      _error = null;
      _offline = false;
    });
  }

  void _cancelUpload() => _token?.cancel();

  Future<void> _upload() async {
    // The guard is what stops a double tap from sending twice.
    if (!_canUpload) return;
    FocusScope.of(context).unfocus();
    final file = _file!;
    final token = CancelToken();
    _token = token;
    setState(() {
      _phase = UploadPhase.preparing;
      _fraction = 0;
      _error = null;
      _offline = false;
    });

    try {
      await ref.read(documentCreatorProvider)(
        NewDocumentDraft(
          title: _title.text.trim(),
          fileName: file.name,
          filePath: file.path,
        ),
        onProgress: (sent, total) {
          if (!mounted || token.isCancelled) return;
          final sentAll = total > 0 && sent >= total;
          setState(() {
            _fraction = total > 0 ? sent / total : 0;
            _phase = sentAll ? UploadPhase.processing : UploadPhase.uploading;
          });
        },
        cancelToken: token,
      );
      if (!mounted) return;
      setState(() => _phase = UploadPhase.done);
      // Long enough to read "Uploaded", short enough not to get in the way.
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (mounted) Navigator.of(context).pop(true);
    } on UploadCancelled {
      if (mounted) setState(() => _phase = UploadPhase.idle);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = UploadPhase.failed;
        _error = cleanError(e);
        _offline = e is DocumentUploadException && e.offline;
      });
    } finally {
      if (identical(_token, token)) _token = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final file = _file;
    final problem = _fileProblem;
    final titleError = _titleEdited ? validateDocumentTitle(_title.text) : null;

    return PopScope(
      canPop: !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && mounted) {
          showSnack(context, 'Upload in progress. Tap Cancel upload to stop.');
        }
      },
      child: MorePage(
        title: 'Upload document',
        body: Column(
          children: [
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  const _Label('File'),
                  if (file == null)
                    _ChooseTile(onTap: _replace)
                  else
                    _FileCard(
                      file: file,
                      busy: _busy || _phase == UploadPhase.done,
                      onReplace: _replace,
                      onRemove: _remove,
                    ),
                  if (problem != null) ...[
                    const SizedBox(height: 10),
                    _Notice(text: problem),
                  ],
                  const SizedBox(height: 18),
                  const _Label('Name'),
                  Semantics(
                    label: 'Document name',
                    child: TextField(
                      key: const Key('document-title'),
                      controller: _title,
                      enabled: !_busy && _phase != UploadPhase.done,
                      maxLength: kMaxDocumentTitleLength,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => setState(() => _titleEdited = true),
                      onSubmitted: (_) => _upload(),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white,
                        hintText: 'e.g. Passport',
                        counterText: '',
                        errorText: titleError,
                        helperText: 'Shown to HR with this file.',
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _StatusPanel(
                    phase: _phase,
                    fraction: _fraction,
                    error: _error,
                    offline: _offline,
                  ),
                ],
              ),
            ),
            _Footer(
              phase: _phase,
              canUpload: _canUpload,
              onCancel: () => Navigator.of(context).maybePop(),
              onCancelUpload: _cancelUpload,
              onUpload: _upload,
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 13,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}

/// Shown when nothing is selected (after Remove).
class _ChooseTile extends StatelessWidget {
  const _ChooseTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Choose a file. No file selected.',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Container(
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: _tint.withValues(alpha: 0.45)),
            ),
            child: const Row(
              children: [
                GradientIconTile(
                  icon: HugeIcons.strokeRoundedFileUpload,
                  color: _tint,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Choose a file',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'No file selected yet',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The selected file: name, type, size, and Replace / Remove.
class _FileCard extends StatelessWidget {
  const _FileCard({
    required this.file,
    required this.busy,
    required this.onReplace,
    required this.onRemove,
  });

  final PickedDocument file;
  final bool busy;
  final VoidCallback onReplace;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: true,
            label:
                'Selected file ${file.name}. ${fileSummary(file.name, file.sizeBytes)}',
            child: ExcludeSemantics(
              child: Row(
                children: [
                  _Thumb(file: file),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          file.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          fileSummary(file.name, file.sizeBytes),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: busy ? null : onReplace,
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(_minTap),
                    foregroundColor: _action,
                  ),
                  icon: const Icon(Icons.swap_horiz_rounded, size: 20),
                  label: const Text(
                    'Replace',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              Expanded(
                child: TextButton.icon(
                  onPressed: busy ? null : onRemove,
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(_minTap),
                    foregroundColor: AppColors.redDeep,
                  ),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  label: const Text(
                    'Remove',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.file});

  final PickedDocument file;

  @override
  Widget build(BuildContext context) {
    final fallback = GradientIconTile(
      icon: file.isImage
          ? HugeIcons.strokeRoundedImage01
          : HugeIcons.strokeRoundedFile01,
      color: _tint,
      size: 52,
    );
    if (!file.isImage || kIsWeb) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(52 * 0.32),
      child: Image.file(
        File(file.path),
        width: 52,
        height: 52,
        fit: BoxFit.cover,
        cacheWidth: 156,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.red.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: AppColors.redDeep,
            fontWeight: FontWeight.w600,
            fontSize: 12.5,
            height: 1.35,
          ),
        ),
      ),
    );
  }
}

/// Preparing / uploading / processing / done / failed, announced to screen
/// readers as it changes (the percentage is shown, not read out each tick).
class _StatusPanel extends StatelessWidget {
  const _StatusPanel({
    required this.phase,
    required this.fraction,
    required this.error,
    required this.offline,
  });

  final UploadPhase phase;
  final double fraction;
  final String? error;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    if (phase == UploadPhase.idle) return const SizedBox.shrink();

    final Color color;
    final Widget leading;
    switch (phase) {
      case UploadPhase.done:
        color = AppColors.green;
        leading = const Icon(
          Icons.check_circle_rounded,
          color: AppColors.green,
        );
      case UploadPhase.failed:
        color = AppColors.redDeep;
        leading = Icon(
          offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
          color: AppColors.redDeep,
        );
      default:
        color = _action;
        leading = const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.4),
        );
    }

    final title = uploadStatusText(phase, fraction: fraction);
    final spoken = switch (phase) {
      UploadPhase.preparing => 'Preparing your file',
      UploadPhase.uploading => 'Uploading your document',
      UploadPhase.processing => 'Processing your document',
      UploadPhase.done => 'Document uploaded',
      UploadPhase.failed => 'Upload failed. ${error ?? ''}',
      UploadPhase.idle => '',
    };

    return Semantics(
      liveRegion: true,
      container: true,
      label: spoken,
      child: ExcludeSemantics(
        child: Container(
          key: const Key('upload-status'),
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  leading,
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
              if (phase == UploadPhase.uploading ||
                  phase == UploadPhase.processing ||
                  phase == UploadPhase.preparing) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    minHeight: 6,
                    value: phase == UploadPhase.uploading ? fraction : null,
                  ),
                ),
              ],
              if (phase == UploadPhase.failed && error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.phase,
    required this.canUpload,
    required this.onCancel,
    required this.onCancelUpload,
    required this.onUpload,
  });

  final UploadPhase phase;
  final bool canUpload;
  final VoidCallback onCancel;
  final VoidCallback onCancelUpload;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    final working =
        phase == UploadPhase.preparing ||
        phase == UploadPhase.uploading ||
        phase == UploadPhase.processing;
    // Once every byte is sent the server may already have saved the file, so
    // stopping is no longer honest.
    final canStop =
        phase == UploadPhase.preparing || phase == UploadPhase.uploading;
    final label = switch (phase) {
      UploadPhase.failed => 'Retry upload',
      UploadPhase.done => 'Uploaded',
      _ when working => 'Uploading…',
      _ => 'Upload',
    };

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: working
                    ? (canStop ? onCancelUpload : null)
                    : phase == UploadPhase.done
                    ? null
                    : onCancel,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: Color(0xFFD1D5DB)),
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  working ? 'Cancel upload' : 'Cancel',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                key: const Key('document-upload-submit'),
                onPressed: canUpload ? onUpload : null,
                style: FilledButton.styleFrom(
                  backgroundColor: _action,
                  disabledBackgroundColor: _action.withValues(alpha: 0.35),
                  foregroundColor: Colors.white,
                  disabledForegroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
