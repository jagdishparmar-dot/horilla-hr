import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/dio_client.dart';
import '../../core/security/protected_screen.dart';
import '../../core/storage/token_storage.dart';
import '../home/home_extra_sections.dart';
import '../home/home_typography.dart';
import 'more_models.dart';

const heroGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [homePrimary, Color(0xFF1340B0), homePrimary],
);

/// More screen tokens alias the shared Material 3 home palette.
const moreCanvas = homeCanvas;
const moreText = homeBlack;
const moreMuted = homeGrey;
const moreSecondary = homeGrey;
const moreBlue = homePrimary;
const moreGreen = homeGreen;
const moreRed = homeRed;
const moreHairline = homeLine;
const moreOnPrimary = homeOnPrimary;
const morePrimarySoft = homePrimarySoft;
const moreMutedFill = homeMutedFill;

/// Widest a content column gets on tablets / landscape; phones are unaffected.
const double kMaxContentWidth = 640;

/// Standard page chrome for the secondary screens opened from More.
class MorePage extends StatelessWidget {
  const MorePage({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.floatingActionButton,
    this.bottom,
    this.backLabel,
    this.protect = false,
  });

  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final PreferredSizeWidget? bottom;
  final String? backLabel;

  /// Screenshot blocking, and a release-only debugger gate.
  final bool protect;

  @override
  Widget build(BuildContext context) {
    final page = Theme(
      data: HomeType.of(
        context,
      ).copyWith(colorScheme: homeScheme, scaffoldBackgroundColor: moreCanvas),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: moreCanvas,
        ),
        child: Scaffold(
          backgroundColor: moreCanvas,
          appBar: AppBar(
            backgroundColor: homeSurfaceFill,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            leadingWidth: backLabel == null ? 56 : 96,
            leading: TextButton(
              onPressed: () => Navigator.of(context).maybePop(),
              style: TextButton.styleFrom(
                foregroundColor: moreBlue,
                padding: const EdgeInsets.only(left: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Row(
                children: [
                  const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                  if (backLabel != null) ...[
                    const SizedBox(width: 2),
                    Flexible(
                      child: Text(
                        backLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: HomeType.body(
                          fontWeight: FontWeight.w500,
                          fontSize: 17,
                          color: moreBlue,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            title: Text(
              title,
              style: HomeType.headline(
                color: moreText,
                fontWeight: FontWeight.w600,
                fontSize: 17,
              ),
            ),
            centerTitle: true,
            actions: actions,
            bottom: bottom,
          ),
          floatingActionButton: floatingActionButton,
          body: ConstrainedContent(child: body),
        ),
      ),
    );
    if (!protect) return page;
    return ProtectedScreen(blockWhenCompromised: true, child: page);
  }
}

/// Centers [child] and caps its width so layouts hold up on large screens.
class ConstrainedContent extends StatelessWidget {
  const ConstrainedContent({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kMaxContentWidth),
        child: child,
      ),
    );
  }
}

/// Loading / error / data switch shared by every API-backed screen.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.onRetry,
    required this.builder,
  });

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) {
    return value.when(
      skipLoadingOnReload: true,
      loading: () =>
          const Center(child: CircularProgressIndicator(color: moreBlue)),
      error: (e, _) => CenteredScroll(
        child: ErrorPanel(message: cleanError(e), onRetry: onRetry),
      ),
      data: builder,
    );
  }
}

String cleanError(Object e) => userFacingError(e);

/// Centers a short panel while keeping pull-to-refresh working.
class CenteredScroll extends StatelessWidget {
  const CenteredScroll({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: box.maxHeight.isFinite ? box.maxHeight : 400,
            child: Center(child: child),
          ),
        ],
      ),
    );
  }
}

class ErrorPanel extends StatelessWidget {
  const ErrorPanel({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: moreRed.withValues(alpha: 0.10),
            ),
            child: Center(
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedWifiDisconnected01,
                color: moreRed,
                size: 32,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            "Couldn't load this",
            style: HomeType.headline(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: moreText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: HomeType.body(
              color: moreSecondary,
              fontWeight: FontWeight.w500,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onRetry,
            style: FilledButton.styleFrom(
              backgroundColor: moreBlue,
              foregroundColor: moreOnPrimary,
            ),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class EmptyPanel extends StatelessWidget {
  const EmptyPanel({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.color = moreBlue,
    this.action,
  });

  final List<List<dynamic>> icon;
  final String title;
  final String message;
  final Color color;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  color.withValues(alpha: 0.16),
                  homePurple.withValues(alpha: 0.14),
                ],
              ),
            ),
            child: Center(
              child: HugeIcon(icon: icon, color: color, size: 40),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: HomeType.headline(
              fontWeight: FontWeight.w800,
              fontSize: 17,
              color: moreText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: HomeType.body(
              color: moreSecondary,
              fontWeight: FontWeight.w500,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    this.title,
    this.trailing,
    required this.children,
    this.padding = const EdgeInsets.all(16),
  });

  final String? title;
  final Widget? trailing;
  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final card = Material(
      color: homeSurfaceFill,
      elevation: 0,
      shadowColor: homeShadow.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          color: homeSurfaceFill,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: homeShadow.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: title == null
              ? padding
              : const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ),
    );
    if (title == null) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title!,
                  style: HomeType.body(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: moreMuted,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
        ),
        card,
      ],
    );
  }
}

BoxDecoration cardDecoration({double radius = 20}) {
  return homeSurface(radius: radius);
}

/// Label / value line with a tinted icon. Hidden when [value] is empty.
class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.color = moreBlue,
    this.last = false,
  });

  final List<List<dynamic>> icon;
  final String label;
  final String? value;
  final Color color;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = value;
    if (text == null || text.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: HugeIcon(icon: icon, color: color, size: 16),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: HomeType.body(
                        color: moreMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      text,
                      style: HomeType.headline(
                        color: moreText,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!last) const Divider(height: 1, color: moreHairline),
      ],
    );
  }
}

class Pill extends StatelessWidget {
  const Pill({super.key, required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 11,
        ),
      ),
    );
  }
}

class GradientIconTile extends StatelessWidget {
  const GradientIconTile({
    super.key,
    required this.icon,
    required this.color,
    this.size = 44,
  });

  final List<List<dynamic>> icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(color, Colors.white, 0.3)!, color],
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Center(
        child: HugeIcon(icon: icon, color: Colors.white, size: size * 0.48),
      ),
    );
  }
}

/// `Authorization` header for `/media/...` files, which the server only serves
/// to signed-in callers. Without it every photo redirects to the login page.
final mediaHeadersProvider = FutureProvider.autoDispose<Map<String, String>>((
  ref,
) async {
  ref.watch(accessGenerationProvider);
  final token = await ref.watch(tokenStorageProvider).readAccess();
  if (token == null || token.isEmpty) return const {};
  return {'Authorization': 'Bearer $token'};
});

class EmployeeAvatar extends ConsumerWidget {
  const EmployeeAvatar({
    super.key,
    required this.name,
    this.url,
    this.radius = 30,
  });

  final String name;
  final String? url;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resolved = resolveMediaUrl(url);
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final fallback = Center(
      child: Text(
        initial,
        style: TextStyle(
          color: moreBlue,
          fontWeight: FontWeight.w800,
          fontSize: radius * 0.72,
        ),
      ),
    );
    final headers = ref.watch(mediaHeadersProvider).asData?.value;
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: const BoxDecoration(
        color: morePrimarySoft,
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: resolved == null || headers == null
          ? fallback
          : CachedNetworkImage(
              imageUrl: resolved,
              httpHeaders: headers,
              fit: BoxFit.cover,
              fadeInDuration: const Duration(milliseconds: 150),
              placeholder: (_, _) => fallback,
              errorWidget: (_, _, _) => fallback,
            ),
    );
  }
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Hands [uri] (tel:, mailto:, geo:, https:) to the system. A device with no
/// handler, or any launch failure, becomes a snackbar instead of a crash.
Future<void> openExternal(
  BuildContext context,
  Uri uri, {
  String failMessage = "Couldn't open this on your device.",
}) async {
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    opened = false;
  }
  if (!opened && context.mounted) showSnack(context, failMessage);
}
