import 'dart:async';
import 'dart:math' as math;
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
      this.route = const [],
      this.onExpand,
      this.topInset = 0,
      this.controlsOnTop = false});
  final LatLng? destination;
  final LatLng? partner;
  final List<LatLng> route;

  /// When set, a full-screen button is shown with the map controls.
  final VoidCallback? onExpand;

  /// Height covered by overlays at the top (status pills); camera fitting keeps markers below it.
  final double topInset;

  /// Put the map buttons top-right (used where a panel covers the bottom of the map).
  final bool controlsOnTop;
  @override
  State<LiveTrackMap> createState() => _LiveTrackMapState();
}

class _LiveTrackMapState extends State<LiveTrackMap>
    with SingleTickerProviderStateMixin {
  GoogleMapController? _c;
  bool _fitted = false;
  Size? _mapSize; // last laid-out size of the map, for a bounds margin that fits small cards
  BitmapDescriptor? _home, _vehicle;
  LatLng? _animated;
  late final AnimationController _glide;
  LatLng? _glideFrom, _glideTo;
  DateTime? _lastFixAt;
  DateTime _lastFrame = DateTime.fromMillisecondsSinceEpoch(0);
  bool _followEnabled = true;
  bool _cameraUpdating = false;

  @override
  void initState() {
    super.initState();
    _animated = widget.partner;
    _glide = AnimationController(vsync: this)..addListener(_onGlide);
    _loadIcons();
  }

  /// Moves the partner marker along the straight line between two fixes. Marker updates cross the platform
  /// channel, so frames are throttled to ~30 per second; the final position is always applied.
  void _onGlide() {
    final from = _glideFrom, to = _glideTo;
    if (from == null || to == null || !mounted) return;
    final now = DateTime.now();
    final done = _glide.value >= 1;
    if (!done && now.difference(_lastFrame).inMilliseconds < 33) return;
    _lastFrame = now;
    final t = Curves.easeInOut.transform(_glide.value);
    setState(() => _animated = LatLng(
        from.latitude + (to.latitude - from.latitude) * t,
        from.longitude + (to.longitude - from.longitude) * t));
  }

  /// Glide time follows the update interval (so the marker keeps moving until the next fix arrives),
  /// bounded to 0.6–4 s. Jumps of more than ~2 km (a resumed journey, a corrected fix) are not animated.
  void _moveMarker(LatLng to) {
    final from = _animated;
    final now = DateTime.now();
    final interval = _lastFixAt == null ? 1000 : now.difference(_lastFixAt!).inMilliseconds;
    _lastFixAt = now;
    if (from == null ||
        (from.latitude - to.latitude).abs() + (from.longitude - to.longitude).abs() > .02) {
      _glide.stop();
      setState(() => _animated = to);
      return;
    }
    _glideFrom = from;
    _glideTo = to;
    _glide.duration = Duration(milliseconds: (interval * .9).clamp(600, 4000).round());
    _glide.forward(from: 0);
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
    _glide.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(LiveTrackMap old) {
    super.didUpdateWidget(old);
    final p = widget.partner;
    if (p != old.partner) {
      if (p == null) {
        _glide.stop();
        _animated = null;
      } else {
        _moveMarker(p);
      }
      if (p != null && _followEnabled) _follow(p);
    } else if (widget.destination != old.destination && _followEnabled) {
      _follow(p, force: true);
    }
  }

  /// Frames the partner and the destination together (or zooms in when they are on top of each other).
  Future<void> _fit(GoogleMapController c, LatLng p, LatLng? d) async {
    if (d == null) {
      await c.animateCamera(CameraUpdate.newLatLngZoom(p, 16));
      return;
    }
    if ((p.latitude - d.latitude).abs() < .0008 &&
        (p.longitude - d.longitude).abs() < .0008) {
      await c.animateCamera(CameraUpdate.newLatLngZoom(d, 17));
      return;
    }
    // Frame the partner, the destination and the route between them.
    final pts = [p, d, ...widget.route];
    final sw = LatLng(pts.map((e) => e.latitude).reduce(math.min), pts.map((e) => e.longitude).reduce(math.min));
    final ne = LatLng(pts.map((e) => e.latitude).reduce(math.max), pts.map((e) => e.longitude).reduce(math.max));
    // The margin scales with the map: a fixed 72 px on a 210 px card (44 px of it under the pills) left
    // almost no room, so the camera zoomed out to city level and the two markers sat on top of each other.
    final size = _mapSize;
    final usable = size == null ? 160.0 : math.min(size.width, size.height - widget.topInset);
    final padding = (usable * .16).clamp(20.0, 72.0);
    try {
      await c.animateCamera(CameraUpdate.newLatLngBounds(
          LatLngBounds(southwest: sw, northeast: ne), padding));
    } catch (_) {
      // newLatLngBounds throws before the map has a size; fall back to centring on the partner.
      await c.animateCamera(CameraUpdate.newLatLngZoom(p, 15));
    }
  }

  /// Camera follow: the first fix (or a recenter) frames both markers; afterwards the camera only moves
  /// when the partner is about to leave the visible area, so small GPS steps do not make the map jump.
  Future<void> _follow(LatLng? p, {bool force = false}) async {
    final c = _c;
    if (c == null || _cameraUpdating || !mounted) return;
    final d = widget.destination;
    _cameraUpdating = true;
    try {
      if (p == null) {
        if (d != null && force) await c.animateCamera(CameraUpdate.newLatLngZoom(d, 16));
        return;
      }
      if (force || !_fitted) {
        _fitted = true;
        await _fit(c, p, d);
        return;
      }
      final region = await c.getVisibleRegion();
      if (mounted && _followEnabled && !_comfortablyInside(region, p)) await _fit(c, p, d);
    } catch (_) {
      // Platform view can detach while an animation is queued.
    } finally {
      _cameraUpdating = false;
    }
  }

  /// True when the point is inside the visible region with a 12 % margin on every side.
  static bool _comfortablyInside(LatLngBounds r, LatLng p) {
    final latPad = (r.northeast.latitude - r.southwest.latitude) * .12;
    final lngPad = (r.northeast.longitude - r.southwest.longitude) * .12;
    return p.latitude > r.southwest.latitude + latPad &&
        p.latitude < r.northeast.latitude - latPad &&
        p.longitude > r.southwest.longitude + lngPad &&
        p.longitude < r.northeast.longitude - lngPad;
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
    return LayoutBuilder(builder: (context, constraints) {
      _mapSize = constraints.biggest;
      return _buildMap(context, target, markers);
    });
  }

  Widget _buildMap(BuildContext context, LatLng target, Set<Marker> markers) {
    return Stack(children: [
      GoogleMap(
        initialCameraPosition: CameraPosition(target: target, zoom: 15),
        onMapCreated: (c) {
          _c = c;
          _follow(widget.partner, force: true);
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
        padding: EdgeInsets.only(top: widget.topInset),
        onCameraMoveStarted: () {
          if (!_cameraUpdating && _followEnabled) {
            setState(() => _followEnabled = false);
          }
        },
      ),
      // Controls sit bottom-right so the top edge stays free for status pills and the Google logo
      // (bottom-left) is never covered.
      Positioned(
          top: widget.controlsOnTop ? 8 + widget.topInset : null,
          bottom: widget.controlsOnTop ? null : 8,
          right: 8,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (widget.onExpand != null) ...[
              _MapButton(
                  icon: Icons.open_in_full_rounded,
                  tooltip: context.tr('trk.expand'),
                  onPressed: widget.onExpand!),
              const SizedBox(height: 6),
            ],
            // Recenter frames partner and destination and turns camera follow back on; dragging the map turns it off.
            _MapButton(
                icon: _followEnabled ? Icons.my_location : Icons.location_searching,
                tooltip: context.tr(_followEnabled ? 'trk.followOn' : 'trk.recenter'),
                active: _followEnabled,
                onPressed: () {
                  setState(() => _followEnabled = true);
                  _follow(widget.partner, force: true);
                }),
          ]))
    ]);
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({required this.icon, required this.tooltip, required this.onPressed, this.active = false});
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: Colors.white,
      elevation: 3,
      shadowColor: const Color(0x55000000),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox.square(
          dimension: 40,
          child: Icon(icon, size: 21, color: active ? Brand.blue : Brand.muted),
        ),
      ),
    ),
  );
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
    final now = DateTime.now();
    final age = v.ageSeconds(now);
    final freshness = v.freshness(now, cfg);
    final stale = freshness == LocationFreshness.delayed ||
        freshness == LocationFreshness.unavailable;
    final unavailable = freshness == LocationFreshness.unavailable;
    final showProgress = v.showProgress(now, cfg);
    final arrivingNow = showProgress && isArrivingNow(v.remainingMeters, cfg);
    // Only the server's live route ETA is shown; the booking-time estimate is not a live ETA.
    final eta = showProgress ? v.etaMinutes : null;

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
    } else if (unavailable) {
      headline = context.tr('trk.unavailable');
    } else if (arrivingNow) {
      headline = context.tr('trk.arrivingNow');
    } else {
      headline = eta == null
          ? context.tr('st.ON_THE_WAY')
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
                  controlsOnTop: true,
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
                      if (showProgress)
                        Flexible(
                            child: Text(
                                formatRemainingDistance(v.remainingMeters!),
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
                              child: Text(
                                  '${context.tr(unavailable ? 'trk.unavailable' : 'trk.stale')} · ${trackingAgeLabel(context, age)}',
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      color: Brand.orange,
                                      fontWeight: FontWeight.w700))),
                          TextButton(
                              onPressed: () => ref
                                  .read(trackingFeedProvider(widget.bookingId)
                                      .notifier)
                                  .refresh(),
                              child: Text(context.tr('retry'))),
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

/// "Last update 45 s ago" / "Last update 3 min ago"; empty when there has never been an update.
String trackingAgeLabel(BuildContext context, int? ageSeconds) {
  if (ageSeconds == null) return '';
  final value = ageSeconds < 120
      ? '$ageSeconds ${context.tr('trk.secondsAgo')}'
      : '${ageSeconds ~/ 60} ${context.tr('trk.minutesAgo')}';
  return '${context.tr('trk.lastUpdate')} $value';
}
