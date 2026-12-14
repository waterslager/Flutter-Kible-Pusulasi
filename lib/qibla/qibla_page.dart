import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'qibla_calibration.dart';
import 'qibla_config.dart';
import 'qibla_controller.dart';
import 'qibla_painter.dart';

/// Hazır Kıble Pusulası ekranı.
///
/// Bağımsız kullanım:  `home: const QiblaPage()`
/// Ana projede:        `QiblaPage(controller: QiblaController(locationProvider: ...))`
class QiblaPage extends StatefulWidget {
  const QiblaPage({
    super.key,
    this.controller,
    this.autoStart = false,
    this.demoMode = false,
    this.showTitle = true,
  });

  /// Dışarıdan verilirse sayfa kapanınca dispose EDİLMEZ (sensörler durdurulur).
  final QiblaController? controller;

  /// true ise "Pusulayı Başlat" düğmesine basılmadan başlar.
  final bool autoStart;

  /// Sensörsüz test: kaydırıcıyla telefon yönünü simüle eder.
  final bool demoMode;

  /// Ana projede kendi AppBar'ınız varsa false yapın.
  final bool showTitle;

  @override
  State<QiblaPage> createState() => _QiblaPageState();
}

class _QiblaPageState extends State<QiblaPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final QiblaController _ctrl;
  late final bool _ownsCtrl;
  late final Ticker _ticker;
  late final AnimationController _nudge;
  late final QiblaCompassPainter _painter;
  double _demoValue = 100;

  @override
  void initState() {
    super.initState();
    _ownsCtrl = widget.controller == null;
    _ctrl = widget.controller ?? QiblaController();
    _painter = QiblaCompassPainter(_ctrl);
    _ticker = createTicker((e) => _ctrl.tick(e.inMicroseconds / 1000.0))..start();
    _nudge = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    )..repeat(reverse: true);
    WidgetsBinding.instance.addObserver(this);

    if (widget.demoMode) {
      _ctrl.startDemo();
    } else if (widget.autoStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ctrl.start());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _ctrl.resumeSensors();
    } else if (state == AppLifecycleState.paused) {
      _ctrl.pauseSensors();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _nudge.dispose();
    if (_ownsCtrl) {
      _ctrl.dispose();
    } else {
      _ctrl.stop(notify: false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    double vw(double f, double lo, double hi) => (w * f).clamp(lo, hi);

    return Scaffold(
      backgroundColor: QiblaPalette.bg,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.16),
            radius: 0.95,
            colors: [QiblaPalette.bgCenter, QiblaPalette.bg],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(
                    fontFamily: QiblaConfig.fontFamily,
                    color: Colors.white,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.showTitle) ...[
                        Text(
                          'Kıble Pusulası',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: vw(0.074, 22, 31),
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                            color: QiblaPalette.title,
                            letterSpacing: .2,
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 330),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // Hareketsiz kadran: bir kez çizilir, kare kare yenilenmez.
                              const RepaintBoundary(
                                child: CustomPaint(painter: QiblaFacePainter()),
                              ),
                              CustomPaint(painter: _painter),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      ListenableBuilder(
                        listenable: _ctrl,
                        builder: (context, _) => _lower(context, w, vw),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _lower(BuildContext context, double w,
      double Function(double, double, double) vw) {
    final c = _ctrl;
    final st = c.visualState;
    final main = QiblaPalette.main(st);
    final maxW = math.min(w - 32, 420.0);
    final infoSize = vw(0.052, 17, 20);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (c.hasReading) _directionBadge(c, st, main, maxW, vw),
        if (c.calibrationLow)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              '⚠ Pusula kalibrasyonu düşük. Telefonu havada 8 çizerek kalibre edin.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, height: 1.35, color: Color(0xFFF0C96B)),
            ),
          ),
        if (c.fieldWarning)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              '⚠ Güçlü manyetik alan algılandı. Metal eşya, kılıf mıknatısı veya hoparlörden uzaklaşın.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, height: 1.35, color: Color(0xFFF0C96B)),
            ),
          ),
        if (c.phase != QiblaPhase.running) _startButton(c),
        const SizedBox(height: 16),
        _infoCard(c, st, infoSize),
        const SizedBox(height: 10),
        _vibrationRow(c),
        TextButton.icon(
          onPressed: () =>
              showQiblaCalibration(context, vibration: c.vibrationEnabled),
          icon: const Icon(Icons.explore_outlined, size: 18),
          label: const Text('Pusulayı kalibre et'),
          style: TextButton.styleFrom(foregroundColor: QiblaPalette.title),
        ),
        if (c.status.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              c.status,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: c.statusIsError
                    ? const Color(0xFFFF8F82)
                    : QiblaPalette.textSoft,
              ),
            ),
          ),
        if (widget.demoMode) _demoSlider(),
        const SizedBox(height: 18),
        const Text(
          'En iyi sonuç için telefonu yatay ve düz tutun. Metal eşyalardan ve manyetik alanlardan uzak durun.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 9.5, height: 1.4, color: QiblaPalette.noteDim),
        ),
        const SizedBox(height: 5),
        const Text(
          'İpucu: Telefonu havada 8 çizerek kalibre edin.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 9.5, height: 1.4, color: QiblaPalette.noteDim2),
        ),
      ],
    );
  }

  Widget _directionBadge(QiblaController c, QiblaVisualState st, Color main,
      double maxW, double Function(double, double, double) vw) {
    final ok = c.aligned;
    final right = c.diff > 0;
    final textColor = QiblaPalette.text(st);
    final fs = vw(0.056, 19, 24);

    final icon = ok
        ? Icons.check_rounded
        : (right
            ? Icons.keyboard_double_arrow_right_rounded
            : Icons.keyboard_double_arrow_left_rounded);

    Widget chipIcon = Icon(icon, size: ok ? 26 : 28, color: textColor);
    if (!ok) {
      chipIcon = AnimatedBuilder(
        animation: _nudge,
        builder: (_, child) {
          final t = Curves.easeInOut.transform(_nudge.value);
          final dx = right ? -3 + 8 * t : 3 - 8 * t; // oklar gösterdiği yöne gidip gelir
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
        child: chipIcon,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.ease,
        width: ok ? math.min(maxW, 340) : math.min(maxW * .9, 298),
        padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
        decoration: BoxDecoration(
          color: main.withValues(alpha: .10),
          border: Border.all(color: main, width: 1.6),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: main.withValues(alpha: .24),
                border: Border.all(color: main, width: 1.6),
                borderRadius: BorderRadius.circular(999),
              ),
              child: chipIcon,
            ),
            const SizedBox(width: 12),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  ok ? 'Kıble yönündesiniz!' : (right ? 'Sağa dön' : 'Sola dön'),
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: fs,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    color: textColor, // kırmızı (sola/sağa dön) veya yeşil
                  ),
                ),
              ),
            ),
            if (!ok) ...[
              const SizedBox(width: 12),
              Text(
                '${c.diff.abs().toStringAsFixed(0)}°',
                style: TextStyle(
                  fontSize: fs,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _startButton(QiblaController c) {
    final busy = c.phase == QiblaPhase.starting;
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Opacity(
        opacity: busy ? .75 : 1,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF3BEA94), Color(0xFF22C477)],
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x4022C477),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: busy ? null : c.start,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                alignment: Alignment.center,
                child: Text(
                  c.retry ? 'Tekrar Dene' : 'Pusulayı Başlat',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF07150E),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoCard(QiblaController c, QiblaVisualState st, double size) {
    final headingColor = switch (st) {
      QiblaVisualState.ok => QiblaPalette.good,
      QiblaVisualState.bad => QiblaPalette.badText,
      QiblaVisualState.idle => QiblaPalette.phoneLabel,
    };
    final base =
        TextStyle(fontSize: size, height: 1.8, color: QiblaPalette.phoneLabel);
    final bold = base.copyWith(fontWeight: FontWeight.w700);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: QiblaPalette.cardFill.withValues(alpha: .75),
        border: Border.all(color: QiblaPalette.cardBorder.withValues(alpha: .7)),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        children: [
          Text.rich(
            TextSpan(style: base, children: [
              const TextSpan(text: 'Telefon yönü: '),
              TextSpan(
                text: c.hasReading ? '${c.heading.toStringAsFixed(1)}°' : '--°',
                style: bold.copyWith(color: headingColor),
              ),
            ]),
            textAlign: TextAlign.center,
          ),
          Text.rich(
            TextSpan(
                style: base.copyWith(color: QiblaPalette.target),
                children: [
                  const TextSpan(text: 'Kıble açısı: '),
                  TextSpan(
                    text: c.qibla != null ? '${c.qibla!.toStringAsFixed(1)}°' : '--°',
                    style: bold.copyWith(color: QiblaPalette.target),
                  ),
                ]),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _vibrationRow(QiblaController c) {
    return InkWell(
      onTap: () => c.setVibrationEnabled(!c.vibrationEnabled),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 28,
              height: 28,
              child: Checkbox(
                value: c.vibrationEnabled,
                onChanged: (v) => c.setVibrationEnabled(v ?? false),
                activeColor: QiblaPalette.good,
                checkColor: QiblaPalette.bg,
                side: const BorderSide(color: QiblaPalette.idle, width: 1.6),
              ),
            ),
            const SizedBox(width: 7),
            const Text(
              'Titreşim',
              style: TextStyle(fontSize: 16, color: QiblaPalette.textSoft),
            ),
          ],
        ),
      ),
    );
  }

  Widget _demoSlider() {
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          const Text('Test modu — telefon yönü:', style: TextStyle(fontSize: 14)),
          Slider(
            value: _demoValue,
            min: 0,
            max: 360,
            onChanged: (v) {
              setState(() => _demoValue = v);
              _ctrl.demoFeed(v);
            },
          ),
        ],
      ),
    );
  }
}
