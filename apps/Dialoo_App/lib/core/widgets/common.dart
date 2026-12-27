import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../app/theme/app_theme.dart';
import '../localization/strings.dart';
export '../localization/strings.dart';
import '../network/api_exception.dart';

/// Filled button with a built-in busy state. While busy it ignores taps, which also prevents double submits
/// of non-idempotent calls (booking creation, OTP, payments).
class BusyButton extends StatelessWidget {
  const BusyButton(
      {super.key,
      required this.label,
      required this.onPressed,
      this.busy = false,
      this.outlined = false,
      this.icon,
      this.color});
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final bool outlined;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? SizedBox(
            height: 22,
            width: 22,
            child: CircularProgressIndicator(
                strokeWidth: 2.5, color: outlined ? Brand.blue : Colors.white))
        : Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              Icon(icon, size: 20),
              const SizedBox(width: 8)
            ],
            Flexible(child: Text(label, textAlign: TextAlign.center)),
          ]);
    final cb = busy ? null : onPressed;
    return outlined
        ? OutlinedButton(onPressed: cb, child: child)
        : FilledButton(
            style: color == null
                ? null
                : FilledButton.styleFrom(backgroundColor: color),
            onPressed: cb,
            child: child);
  }
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox(
      {super.key, this.height = 16, this.width, this.radius = 10});
  final double height;
  final double? width;
  final double radius;
  @override
  Widget build(BuildContext context) => Shimmer.fromColors(
        baseColor: const Color(0xFFE9EEF6),
        highlightColor: const Color(0xFFF7F9FC),
        child: Container(
            height: height,
            width: width,
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(radius))),
      );
}

class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 6, this.itemHeight = 88});
  final int count;
  final double itemHeight;
  @override
  Widget build(BuildContext context) => ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) =>
            SkeletonBox(height: itemHeight, radius: Brand.radius),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState(
      {super.key,
      required this.title,
      this.subtitle,
      this.icon = Icons.inbox_outlined,
      this.action});
  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                  color: Brand.blueSoft, shape: BoxShape.circle),
              child: Icon(icon, size: 28, color: Brand.blue),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall)
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ]),
        ),
      );
}

/// Error panel that explains WHAT failed (offline vs DNS vs timeout vs TLS vs server down ...).
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final e = error is ApiException ? error as ApiException : null;
    final s = context.s;
    final kind = e?.kind ?? ApiErrorKind.unknown;
    final title = e == null
        ? s.t('err.generic')
        : (kind == ApiErrorKind.badRequest ||
                kind == ApiErrorKind.validation ||
                kind == ApiErrorKind.notFound ||
                kind == ApiErrorKind.conflict)
            ? e.displayMessage
            : s.errorTitle(kind);
    final icon = switch (kind) {
      ApiErrorKind.noInternet => Icons.wifi_off_rounded,
      ApiErrorKind.dnsFailure => Icons.dns_outlined,
      ApiErrorKind.tlsFailure => Icons.lock_outline,
      ApiErrorKind.connectTimeout ||
      ApiErrorKind.serverTimeout =>
        Icons.hourglass_bottom_rounded,
      ApiErrorKind.serverUnreachable ||
      ApiErrorKind.serverUnavailable =>
        Icons.cloud_off_rounded,
      _ => Icons.error_outline_rounded,
    };
    return EmptyState(
      icon: icon,
      title: title,
      subtitle: (e != null && e.statusCode != null && e.isConnectivityRelated)
          ? 'HTTP ${e.statusCode}'
          : null,
      action: onRetry == null
          ? null
          : FilledButton.tonal(onPressed: onRetry, child: Text(s.t('retry'))),
    );
  }
}

String errorMessage(BuildContext context, Object e) {
  if (e is ApiException) {
    switch (e.kind) {
      case ApiErrorKind.badRequest:
      case ApiErrorKind.validation:
      case ApiErrorKind.conflict:
      case ApiErrorKind.notFound:
      case ApiErrorKind.forbidden:
        // Field details from server validation are English, so a translated summary is shown on its own.
        return e.details.isNotEmpty && e.localizedMessage == null
            ? '${e.message}\n${e.details.take(3).join('\n')}'
            : e.displayMessage;
      case ApiErrorKind.rateLimited:
        return e.retryAfterSeconds == null
            ? context.s.errorTitle(e.kind)
            : '${e.displayMessage} (${e.retryAfterSeconds}s)';
      case ApiErrorKind.otpProvider:
        return e.displayMessage;
      default:
        return context.s.errorTitle(e.kind);
    }
  }
  return context.s.t('err.generic');
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
      content: Text(message), backgroundColor: error ? Brand.red : Brand.ink));
}

void showError(BuildContext context, Object e) =>
    showSnack(context, errorMessage(context, e), error: true);

Future<bool> confirmDialog(BuildContext context,
    {required String title,
    String? body,
    String? yes,
    bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: body == null ? null : Text(body),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.tr('cancel'))),
        FilledButton(
          style: FilledButton.styleFrom(
              minimumSize: const Size(96, 44),
              backgroundColor: danger ? Brand.red : null),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(yes ?? ctx.tr('confirm')),
        ),
      ],
    ),
  );
  return r ?? false;
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final String status;

  static (Color, Color) colors(String s) {
    switch (s) {
      case 'COMPLETED':
        return (const Color(0xFFE8F8EF), const Color(0xFF0B6B3A));
      case 'ACCEPTED':
      case 'ON_THE_WAY':
      case 'IN_PROGRESS':
        return (Brand.blueSoft, Brand.blue);
      case 'REQUESTED':
        return (const Color(0xFFFFF3E0), const Color(0xFF9A4A07));
      default:
        return (const Color(0xFFFEE4E2), const Color(0xFFB42318));
    }
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = colors(status);
    final label = context.s.t('st.$status');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(label == 'st.$status' ? status : label,
          style:
              TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 12)),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing, this.onTrailing});
  final String text;
  final String? trailing;
  final VoidCallback? onTrailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
        child: Row(children: [
          Expanded(
              child: Text(text,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontSize: 18))),
          if (trailing != null)
            Flexible(
                child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                        onPressed: onTrailing,
                        child: Text(trailing!, textAlign: TextAlign.end)))),
        ]),
      );
}

/// Category/service icon: bundled Dialoo artwork (copied from the web app's public/service-icons) with an emoji fallback.
class CategoryIcon extends StatelessWidget {
  const CategoryIcon(
      {super.key, required this.slug, this.emoji, this.size = 56});
  final String? slug;
  final String? emoji;
  final double size;
  @override
  Widget build(BuildContext context) {
    final fallback = Center(
        child: Text(emoji ?? '🛠️', style: TextStyle(fontSize: size * 0.5)));
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
          color: Brand.blueSoft,
          borderRadius: BorderRadius.circular(size * 0.28)),
      clipBehavior: Clip.antiAlias,
      child: slug == null
          ? fallback
          : Image.asset('assets/service-icons/$slug.webp',
              fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback),
    );
  }
}

class EmojiAvatar extends StatelessWidget {
  const EmojiAvatar(this.emoji, {super.key, this.size = 52});
  final String? emoji;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: Brand.blueSoft,
            borderRadius: BorderRadius.circular(size * 0.28)),
        child: emoji == null || emoji!.trim().isEmpty
            ? Icon(Icons.person_outline_rounded,
                size: size * .55, color: Brand.blue)
            : Text(emoji!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: size * 0.45)),
      );
}

class RatingPill extends StatelessWidget {
  const RatingPill({super.key, required this.rating, this.count});
  final double? rating;
  final int? count;
  @override
  Widget build(BuildContext context) {
    if (rating == null || rating == 0) return const SizedBox.shrink();
    return Wrap(
      spacing: 4,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.star_rounded, size: 16, color: Brand.amber),
          const SizedBox(width: 2),
          Flexible(
              child: Text(rating!.toStringAsFixed(1),
                  style: const TextStyle(fontWeight: FontWeight.w800))),
        ]),
        if (count != null)
          Text('($count)', style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

/// Banner shown while a Render cold start is being retried.
class ServerWakeBanner extends StatelessWidget {
  const ServerWakeBanner({super.key, required this.listenable});
  final ValueNotifier<bool> listenable;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: listenable,
        builder: (_, waking, __) => AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: waking
              ? Material(
                  color: Brand.orangeSoft,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: Row(children: [
                        const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Text(context.tr('wake'),
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600))),
                      ]),
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      );
}

String rupees(Object? v) {
  final n = v is num ? v : num.tryParse('${v ?? ''}');
  if (n == null) return '—';
  final s =
      n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(2);
  return '₹$s';
}
