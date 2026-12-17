import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../partner/partner_avatar.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import 'tracking_controllers.dart';
import 'tracking_data.dart';

/// Map with partner marker (animated updates), destination marker and route polyline.
/// Marker updates are cheap: only the changed marker set is rebuilt and the camera is only moved when the pin leaves the viewport.
class LiveTrackMap extends StatefulWidget {
  const LiveTrackMap(
      {super.key,
      required this.destination,
      this.partner,
      this.route = const []});
  final LatLng? destination;
  final LatLng? partner;
  final List<LatLng> route;
  @override
  State<LiveTrackMap> createState() => _LiveTrackMapState();
}

class _LiveTrackMapState extends State<LiveTrackMap> {
  GoogleMapController? _c;
  LatLng? _lastFit;
  BitmapDescriptor? _home, _vehicle;
  LatLng? _animated;
  Timer? _animation;
  bool _followEnabled = true;
  bool _cameraUpdating = false;

  @override
  void initState() {
    super.initState();
    _animated = widget.partner;
    _loadIcons();
  }

  Future<BitmapDescriptor> _icon(IconData icon, Color color) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawCircle(const Offset(48, 48), 45, Paint()..color = Colors.white);
    canvas.drawCircle(const Offset(48, 48), 40, Paint()..color = color);
    final painter = TextPainter(
        text: TextSpan(
            text: String.fromCharCode(icon.codePoint),
            style: TextStyle(
                fontFamily: icon.fontFamily,
                package: icon.fontPackage,
                fontSize: 52,
                color: Colors.white)),
        textDirection: TextDirection.ltr)
      ..layout();
    painter.paint(
        canvas, Offset(48 - painter.width / 2, 48 - painter.height / 2));
    final picture = recorder.endRecording();
    final image = await picture.toImage(96, 96);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    return BitmapDescriptor.bytes(bytes!.buffer.asUint8List(),
        width: 44, height: 44);
  }

  Future<void> _loadIcons() async {
    final home = await _icon(Icons.home_rounded, Brand.ink);
    final vehicle = await _icon(Icons.two_wheeler_rounded, Brand.blue);
    if (mounted) {
      setState(() {
        _home = home;
        _vehicle = vehicle;
      });
    }
  }

  @override
  void dispose() {
    _animation?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(LiveTrackMap old) {
    super.didUpdateWidget(old);
    final p = widget.partner;
    if (p != old.partner) {
      _animation?.cancel();
      final from = _animated;
      if (p == null || from == null) {
        _animated = p;
      } else {
        var frame = 0;
        _animation = Timer.periodic(const Duration(milliseconds: 50), (timer) {
          if (!mounted) {
            timer.cancel();
            return;
          }
          final t = ++frame / 12;
          setState(() => _animated = LatLng(
              from.latitude + (p.latitude - from.latitude) * t,
              from.longitude + (p.longitude - from.longitude) * t));
          if (frame >= 12) timer.cancel();
        });
      }
      if (p != null && _followEnabled) _follow(p);
    }
  }

  Future<void> _follow(LatLng p) async {
    final c = _c;
    if (c == null || _cameraUpdating || !mounted) return;
    _cameraUpdating = true;
    try {
    final d = widget.destination;
    if (d != null && _lastFit == null) {
      if ((p.latitude - d.latitude).abs() < .001 &&
          (p.longitude - d.longitude).abs() < .001) {
        _lastFit = p;
        await c.animateCamera(CameraUpdate.newLatLngZoom(d, 16));
        return;
      }
      _lastFit = p;
      final sw = LatLng(p.latitude < d.latitude ? p.latitude : d.latitude,
          p.longitude < d.longitude ? p.longitude : d.longitude);
      final ne = LatLng(p.latitude > d.latitude ? p.latitude : d.latitude,
          p.longitude > d.longitude ? p.longitude : d.longitude);
      try {
        await c.animateCamera(CameraUpdate.newLatLngBounds(
            LatLngBounds(southwest: sw, northeast: ne), 80));
      } catch (_) {
        await c.animateCamera(CameraUpdate.newLatLngZoom(p, 15));
      }
      return;
    }
    final region = await c.getVisibleRegion();
    if (mounted && _followEnabled && !region.contains(p)) await c.animateCamera(CameraUpdate.newLatLng(p));
    } catch (_) {
      // Platform view can detach while an animation is queued.
    } finally {
      _cameraUpdating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final target =
        widget.partner ?? widget.destination ?? const LatLng(28.073, 78.753);
    final coincident = _animated != null && _animated == widget.destination;
    final markers = <Marker>{
      if (widget.destination != null)
        Marker(
            markerId: const MarkerId('dest'),
            infoWindow: InfoWindow(title: context.tr('trk.destination')),
            zIndexInt: 1,
            position: widget.destination!,
            icon: _home ??
                BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
            anchor: coincident ? const Offset(1, .5) : const Offset(.5, .5)),
      if (_animated != null)
        Marker(
            markerId: const MarkerId('partner'),
            infoWindow: InfoWindow(title: context.tr(_animated == widget.destination ? 'trk.partnerAtDestination' : 'ab.partnerFallback')),
            zIndexInt: 2,
            position: _animated!,
            icon: _vehicle ??
                BitmapDescriptor.defaultMarkerWithHue(
                    BitmapDescriptor.hueAzure),
            anchor: coincident ? const Offset(0, .5) : const Offset(.5, .5)),
    };
    return Stack(children: [
      GoogleMap(
        initialCameraPosition: CameraPosition(target: target, zoom: 15),
        onMapCreated: (c) {
          _c = c;
          if (widget.partner != null) _follow(widget.partner!);
        },
        markers: markers,
        polylines: {
          if (widget.route.length > 1)
            Polyline(
                polylineId: const PolylineId('route'),
                points: widget.route,
                color: Brand.blue,
                width: 5,
                jointType: JointType.round,
                startCap: Cap.roundCap,
                endCap: Cap.roundCap)
        },
        myLocationButtonEnabled: false,
        zoomControlsEnabled: false,
        mapToolbarEnabled: false,
        compassEnabled: false,
        onCameraMoveStarted: () {
          if (!_cameraUpdating && _followEnabled) {
            setState(() => _followEnabled = false);
          }
        },
      ),
      Positioned(
          top: 8,
          right: 8,
          child: Column(children: [
            FloatingActionButton.small(
                heroTag: null,
                backgroundColor: Colors.white,
                onPressed: () {
                  _followEnabled = true;
                  _lastFit = null;
                  final p = widget.partner ?? widget.destination;
                  if (p != null) _follow(p);
                },
                tooltip: context.tr('trk.destination'),
                child: const Icon(Icons.my_location, color: Brand.blue)),
            const SizedBox(height: 4),
            FloatingActionButton.small(
                heroTag: null,
                backgroundColor: Colors.white,
                onPressed: () {
                  _followEnabled = !_followEnabled;
                  setState(() {});
                },
                child: Icon(
                    _followEnabled ? Icons.lock_open : Icons.pan_tool_outlined,
                    color: Brand.blue)),
          ]))
    ]);
  }
}

/// Customer live tracking. States follow the backend: NONE -> ACTIVE (journey) -> ARRIVED | ENDED.
class LiveTrackingScreen extends ConsumerStatefulWidget {
  const LiveTrackingScreen({super.key, required this.bookingId});
  final int bookingId;
  @override
  ConsumerState<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends ConsumerState<LiveTrackingScreen>
    with WidgetsBindingObserver {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startClock();
  }

  void _startClock() {
    _tick ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startClock();
      ref.read(trackingFeedProvider(widget.bookingId).notifier).refresh();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _tick?.cancel();
      _tick = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(trackingFeedProvider(widget.bookingId));
    final cfg =
        ref.watch(trackingConfigProvider).valueOrNull ?? const TrackingConfig();
    final snap = v.snap;
    final avatarIndex = (snap?.partner['avatar_index'] as num?)?.toInt() ?? 0;
    final age = v.lastUpdate == null
        ? null
        : DateTime.now().difference(v.lastUpdate!).inSeconds;
    final stale = age != null && age > cfg.staleWarningSeconds;
    final unavailable = age != null && age > cfg.unavailableSeconds;
    final eta = v.etaMinutes ?? snap?.fallbackEta;

    String headline;
    if (snap == null) {
      headline = context.tr('loading');
    } else if (v.arrived) {
      headline = context.tr('trk.arrived');
    } else if (!snap.active) {
      headline = snap.journeyState == 'ENDED'
          ? context.tr('trk.ended')
          : context.tr('trk.notStarted');
    } else if (v.live == null) {
      headline = context.tr('trk.waiting');
    } else {
      headline = eta == null
          ? (snap.partner['name']?.toString() ?? '')
          : '${context.tr('trk.eta')} $eta ${context.tr('trk.min')}';
    }

    return Scaffold(
      body: Stack(children: [
        Positioned.fill(
          child: v.error != null && snap == null
              ? ErrorState(
                  error: v.error!,
                  onRetry: () => ref
                      .read(trackingFeedProvider(widget.bookingId).notifier)
                      .refresh())
              : snap == null
                  ? const Center(child: CircularProgressIndicator())
                  : LiveTrackMap(
                  destination: snap.destination,
                  partner: (snap.active == true || v.arrived) ? v.live : null,
                  route: v.arrived ? const [] : v.route),
        ),
        SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(12),
                child: CircleAvatar(
                    backgroundColor: Colors.white,
                    child: IconButton(
                        icon: const Icon(Icons.arrow_back, color: Brand.ink),
                        onPressed: () => context.pop())))),
        Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            child: Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(color: Color(0x33000000), blurRadius: 16)
                  ]),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      SharedPartnerImage(
                        url: snap?.partner['photo_url']?.toString(),
                        size: 46,
                        fallback: avatarIndex > 0 ? PartnerAvatar(index: avatarIndex, size: 46)
                            : EmojiAvatar(snap?.partner['avatarEmoji']?.toString(), size: 46),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(headline,
                                style: const TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.w900)),
                            if (snap != null)
                              Text(snap.partner['name']?.toString() ?? '',
                                  style: Theme.of(context).textTheme.bodySmall)
                          ])),
                      if (v.remainingMeters != null && snap?.active == true)
                        Flexible(
                            child: Text(
                                '${(v.remainingMeters! / 1000).toStringAsFixed(1)} km',
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: Brand.blue))),
                    ]),
                    if (snap?.active == true &&
                        !v.arrived &&
                        stale)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(children: [
                          Icon(
                              unavailable
                                  ? Icons.signal_wifi_connected_no_internet_4
                                  : Icons.sync,
                              size: 16,
                              color: Brand.orange),
                          const SizedBox(width: 6),
                          Expanded(
                              child: Text(context.tr('trk.stale'),
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      color: Brand.orange,
                                      fontWeight: FontWeight.w700))),
                        ]),
                      ),
                  ]),
            ),
          ),
        ),
      ]),
    );
  }
}
