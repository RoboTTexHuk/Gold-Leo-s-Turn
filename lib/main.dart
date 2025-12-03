import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform, HttpHeaders, HttpClient, ContentType, HttpRequest, HttpServer, InternetAddress, HttpStatus;
import 'dart:math';

import 'package:appsflyer_sdk/appsflyer_sdk.dart' as af_core;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel, SystemChrome, SystemUiOverlayStyle, rootBundle, ByteData;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' as r;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:goldenleoturn/pushgold.dart';
import 'package:http/http.dart' as http;
import 'package:logger/logger.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:url_launcher/url_launcher.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz_zone;

// ============================================================================
// Константы (тени)
// ============================================================================
const String shadow_const_loaded_once_key = "loaded_event_sent_once";
const String shadow_const_stat_endpoint = "https://adser.goldenleo.monster/stat";
const String shadow_const_cached_fcm_key = "cached_fcm_token";

// ============================================================================
// ShadowBarrel — контейнер сервисов
// ============================================================================
class shadow_barrel {
  static final shadow_barrel shadow_singleton = shadow_barrel._shadow_ctor();
  shadow_barrel._shadow_ctor();

  factory shadow_barrel() => shadow_singleton;

  final FlutterSecureStorage shadow_secure = const FlutterSecureStorage();
  final shadow_log shadow_logr = shadow_log();
  final Connectivity shadow_connectivity = Connectivity();
}

class shadow_log {
  final Logger shadow_logger = Logger();
  void shadow_info(Object shadow_msg) => shadow_logger.i(shadow_msg);
  void shadow_warn(Object shadow_msg) => shadow_logger.w(shadow_msg);
  void shadow_error(Object shadow_msg) => shadow_logger.e(shadow_msg);
}

// ============================================================================
// ShadowNet — сеть
// ============================================================================
class shadow_net {
  final shadow_barrel shadow_bar = shadow_barrel();

  Future<bool> shadow_is_online() async {
    final shadow_conn = await shadow_bar.shadow_connectivity.checkConnectivity();
    return shadow_conn != ConnectivityResult.none;
  }

  Future<void> shadow_post_json(String shadow_url, Map<String, dynamic> shadow_body) async {
    try {
      await http.post(
        Uri.parse(shadow_url),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(shadow_body),
      );
    } catch (e) {
      shadow_bar.shadow_logr.shadow_error("castBottleJson error: $e");
    }
  }
}

// ============================================================================
// ShadowDevice — сведения об устройстве
// ============================================================================
class shadow_device {
  String? shadow_device_id;
  String? shadow_session_id = "mafia-one-off";
  String? shadow_platform;
  String? shadow_os_version;
  String? shadow_app_version;
  String? shadow_language;
  String? shadow_timezone;
  bool shadow_push_enabled = true;

  Future<void> shadow_collect() async {
    final shadow_info = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final a = await shadow_info.androidInfo;
      shadow_device_id = a.id;
      shadow_platform = "android";
      shadow_os_version = a.version.release;
    } else if (Platform.isIOS) {
      final i = await shadow_info.iosInfo;
      shadow_device_id = i.identifierForVendor;
      shadow_platform = "ios";
      shadow_os_version = i.systemVersion;
    }
    final info = await PackageInfo.fromPlatform();
    shadow_app_version = info.version;
    shadow_language = Platform.localeName.split('_')[0];
    shadow_timezone = tz_zone.local.name;
    shadow_session_id = "voyage-${DateTime.now().millisecondsSinceEpoch}";
  }

  Map<String, dynamic> shadow_as_map({String? shadow_fcm}) => {
    "fcm_token": shadow_fcm ?? 'missing_token',
    "device_id": shadow_device_id ?? 'missing_id',
    "app_name": "goldleo",
    "instance_id": shadow_session_id ?? 'missing_session',
    "platform": shadow_platform ?? 'missing_system',
    "os_version": shadow_os_version ?? 'missing_build',
    "app_version": shadow_app_version ?? 'missing_app',
    "language": shadow_language ?? 'en',
    "timezone": shadow_timezone ?? 'UTC',
    "push_enabled": shadow_push_enabled,
  };
}

// ============================================================================
// ShadowAppsFlyer — интеграция с AppsFlyer
// ============================================================================
class shadow_appsflyer with ChangeNotifier {
  af_core.AppsFlyerOptions? shadow_af_options;
  af_core.AppsflyerSdk? shadow_af_sdk;

  String shadow_af_uid = "";
  String shadow_af_payload = "";

  void shadow_init(VoidCallback shadow_nudge) {
    final shadow_cfg = af_core.AppsFlyerOptions(
      afDevKey: "qsBLmy7dAXDQhowM8V3ca4",
      appId: "6756060827",
      showDebug: true,
      timeToWaitForATTUserAuthorization: 0,
    );
    shadow_af_options = shadow_cfg;
    shadow_af_sdk = af_core.AppsflyerSdk(shadow_cfg);

    shadow_af_sdk?.initSdk(
      registerConversionDataCallback: true,
      registerOnAppOpenAttributionCallback: true,
      registerOnDeepLinkingCallback: true,
    );
    shadow_af_sdk?.startSDK(
      onSuccess: () => shadow_barrel().shadow_logr.shadow_info("Consigliere hoisted"),
      onError: (int shadow_code, String shadow_msg) =>
          shadow_barrel().shadow_logr.shadow_error("Consigliere storm $shadow_code: $shadow_msg"),
    );
    shadow_af_sdk?.onInstallConversionData((shadow_loot) {
      shadow_af_payload = shadow_loot.toString();
      shadow_nudge();
      notifyListeners();
    });
    shadow_af_sdk?.getAppsFlyerUID().then((shadow_val) {
      shadow_af_uid = shadow_val.toString();
      shadow_nudge();
      notifyListeners();
    });
  }
}

// ============================================================================
// Riverpod/Provider теневые
// ============================================================================
final shadow_device_provider = r.FutureProvider<shadow_device>((shadow_ref) async {
  final shadow_dev = shadow_device();
  await shadow_dev.shadow_collect();
  return shadow_dev;
});

final shadow_appsflyer_provider = p.ChangeNotifierProvider<shadow_appsflyer>(
  create: (_) => shadow_appsflyer(),
);

// ============================================================================
// Фоновые сообщения FCM — тень
// ============================================================================
@pragma('vm:entry-point')
Future<void> shadow_on_background_message(RemoteMessage shadow_msg) async {
  shadow_barrel().shadow_logr.shadow_info("bg-parrot: ${shadow_msg.messageId}");
  shadow_barrel().shadow_logr.shadow_info("bg-cargo: ${shadow_msg.data}");
}

// ============================================================================
// ShadowFcmBridge — мост получения токена из нативного канала
// ============================================================================
class shadow_fcm_bridge extends ChangeNotifier {
  final shadow_barrel shadow_bar = shadow_barrel();
  String? shadow_token;
  final List<void Function(String)> shadow_awaiters = [];

  String? get shadow_get_token => shadow_token;

  shadow_fcm_bridge() {
    const MethodChannel('com.example.fcm/token').setMethodCallHandler((shadow_call) async {
      if (shadow_call.method == 'setToken') {
        final String shadow_val = shadow_call.arguments as String;
        if (shadow_val.isNotEmpty) {
          shadow_set_token(shadow_val);
        }
      }
    });
    shadow_restore_cached();
  }

  Future<void> shadow_restore_cached() async {
    try {
      final shadow_prefs = await SharedPreferences.getInstance();
      final shadow_cached = shadow_prefs.getString(shadow_const_cached_fcm_key);
      if (shadow_cached != null && shadow_cached.isNotEmpty) {
        shadow_set_token(shadow_cached, shadow_notify_native: false);
      } else {
        final shadow_sec = await shadow_bar.shadow_secure.read(key: shadow_const_cached_fcm_key);
        if (shadow_sec != null && shadow_sec.isNotEmpty) {
          shadow_set_token(shadow_sec, shadow_notify_native: false);
        }
      }
    } catch (_) {}
  }

  void shadow_set_token(String shadow_new, {bool shadow_notify_native = true}) async {
    shadow_token = shadow_new;
    try {
      final shadow_prefs = await SharedPreferences.getInstance();
      await shadow_prefs.setString(shadow_const_cached_fcm_key, shadow_new);
      await shadow_bar.shadow_secure.write(key: shadow_const_cached_fcm_key, value: shadow_new);
    } catch (_) {}
    for (final shadow_cb in List.of(shadow_awaiters)) {
      try {
        shadow_cb(shadow_new);
      } catch (e) {
        shadow_bar.shadow_logr.shadow_warn("parrot-waiter error: $e");
      }
    }
    shadow_awaiters.clear();
    notifyListeners();
  }

  Future<void> shadow_await_token(Function(String shadow_t) shadow_on_token) async {
    try {
      await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
      if (shadow_token != null && shadow_token!.isNotEmpty) {
        shadow_on_token(shadow_token!);
        return;
      }
      shadow_awaiters.add(shadow_on_token);
    } catch (e) {
      shadow_bar.shadow_logr.shadow_error("ParrotBridge awaitFeather: $e");
    }
  }
}

// ============================================================================
// Shadow Flame Loader — жёлтое пламя в белых контурах
// ============================================================================
class shadow_lion_mane_loader extends StatefulWidget {
  const shadow_lion_mane_loader({super.key});

  @override
  State<shadow_lion_mane_loader> createState() => _shadow_lion_mane_loader_state();
}

class _shadow_lion_mane_loader_state extends State<shadow_lion_mane_loader> with SingleTickerProviderStateMixin {
  late AnimationController shadow_anim;

  @override
  void initState() {
    super.initState();
    shadow_anim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  @override
  void dispose() {
    shadow_anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size.width * 0.55;
    return RepaintBoundary(
      child: Center(
        child: SizedBox(
          width: size,
          height: size * 1.2,
          child: AnimatedBuilder(
            animation: shadow_anim,
            builder: (context, _) {
              return CustomPaint(
                painter: shadow_flame_painter(progress: shadow_anim.value),
              );
            },
          ),
        ),
      ),
    );
  }
}

class shadow_flame_painter extends CustomPainter {
  final double progress;
  shadow_flame_painter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.75;

    // Базовая форма пламени (груша) через полярную формулу с шумом
    Path buildFlamePath({
      required double baseRadius,
      required double height,
      required double wobbleAmp,
      required double wobbleFreq,
      required double seedPhase,
    }) {
      final steps = 240;
      final path = Path();
      for (int i = 0; i <= steps; i++) {
        final t = i / steps;
        final a = t * 2.0 * pi; // угол
        // Грушевидная форма: радиус снизу больше, кверху уменьшается
        final yNorm = (1.0 - (a / (2 * pi))); // 1..0 по мере обхода
        final pear = 0.55 + 0.45 * MathHelper.sin(a - pi / 2); // немонотонная модуляция
        final wobble =
            1.0 + wobbleAmp * MathHelper.sin(wobbleFreq * a + seedPhase + progress * 2.0 * pi);
        final r = baseRadius * pear * wobble;

        // Перевод в декартовы с вертикальным вытягиванием
        final x = cx + r * MathHelper.sin(a);
        final y = cy - (r * 0.6 + yNorm * height);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
      return path;
    }

    // Много слоёв пламени: от внешнего полу-прозрачного к внутреннему яркому
    final layers = [
      // outer glow
      _FlameLayer(baseRadius: size.width * 0.48, height: size.height * 0.58, wobbleAmp: 0.06, wobbleFreq: 3.0, color1: const Color(0x66FFFFFF), color2: const Color(0x22FFFFFF), blurSigma: 16, stroke: true),
      _FlameLayer(baseRadius: size.width * 0.46, height: size.height * 0.56, wobbleAmp: 0.06, wobbleFreq: 3.0, color1: const Color(0xFFFFF8E1), color2: const Color(0xFFFFECB3), blurSigma: 12, stroke: true),
      // flame body
      _FlameLayer(baseRadius: size.width * 0.44, height: size.height * 0.55, wobbleAmp: 0.08, wobbleFreq: 3.8, color1: const Color(0xFFFFF59D), color2: const Color(0xFFFFD54F), blurSigma: 10),
      _FlameLayer(baseRadius: size.width * 0.38, height: size.height * 0.48, wobbleAmp: 0.09, wobbleFreq: 4.3, color1: const Color(0xFFFFF176), color2: const Color(0xFFFFC107), blurSigma: 8),
      _FlameLayer(baseRadius: size.width * 0.30, height: size.height * 0.40, wobbleAmp: 0.10, wobbleFreq: 4.9, color1: const Color(0xFFFFEE58), color2: const Color(0xFFFFA000), blurSigma: 6),
      _FlameLayer(baseRadius: size.width * 0.24, height: size.height * 0.34, wobbleAmp: 0.11, wobbleFreq: 5.4, color1: const Color(0xFFFFF9C4), color2: const Color(0xFFFFC107), blurSigma: 5),
      _FlameLayer(baseRadius: size.width * 0.18, height: size.height * 0.28, wobbleAmp: 0.12, wobbleFreq: 6.0, color1: const Color(0xFFFFFDE7), color2: const Color(0xFFFFE082), blurSigma: 4),
      // inner core
      _FlameLayer(baseRadius: size.width * 0.12, height: size.height * 0.22, wobbleAmp: 0.14, wobbleFreq: 6.6, color1: const Color(0xFFFFFFFF), color2: const Color(0xFFFFF59D), blurSigma: 3),
    ];

    // Рисуем слои
    for (int i = 0; i < layers.length; i++) {
      final L = layers[i];
      final pth = buildFlamePath(
        baseRadius: L.baseRadius,
        height: L.height,
        wobbleAmp: L.wobbleAmp,
        wobbleFreq: L.wobbleFreq,
        seedPhase: i * 0.7,
      );

      // Заливка
      final rect = Rect.fromLTWH(0, 0, size.width, size.height);
      final shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [L.color1, L.color2],
      ).createShader(rect);

      final fillPaint = Paint()
        ..shader = shader
        ..style = PaintingStyle.fill
        ..maskFilter = L.blurSigma > 0 ? MaskFilter.blur(BlurStyle.normal, L.blurSigma) : null;
      canvas.drawPath(pth, fillPaint);

      // Белый контур
      final strokePaint = Paint()
        ..color = Colors.white.withOpacity(L.stroke ? 0.85 : 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = L.stroke ? 2.2 : 1.2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(pth, strokePaint);
    }

    // Искры
    final sparkPaint = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2)
      ..style = PaintingStyle.fill;

    final sparks = 32;
    for (int i = 0; i < sparks; i++) {
      final t = (i / sparks + progress * 1.5) % 1.0;
      final angle = t * 2 * pi;
      final radius = size.width * 0.5 * (0.85 + 0.15 * MathHelper.sin(6 * angle + i));
      final x = cx + radius * 0.15 * MathHelper.sin(angle * 1.3 + i * 0.7);
      final y = cy - radius * 0.8 * (0.2 + 0.8 * t);
      final r = 0.8 + 1.4 * (0.5 + 0.5 * MathHelper.sin(i * 11.0 + progress * 12.0));
      canvas.drawCircle(Offset(x, y), r, sparkPaint);
    }
  }

  @override
  bool shouldRepaint(covariant shadow_flame_painter oldDelegate) => oldDelegate.progress != progress;
}

class _FlameLayer {
  final double baseRadius;
  final double height;
  final double wobbleAmp;
  final double wobbleFreq;
  final Color color1;
  final Color color2;
  final double blurSigma;
  final bool stroke;
  _FlameLayer({
    required this.baseRadius,
    required this.height,
    required this.wobbleAmp,
    required this.wobbleFreq,
    required this.color1,
    required this.color2,
    required this.blurSigma,
    this.stroke = false,
  });
}

// Утилита sin (можно заменить на dart:math)
class MathHelper {
  static const double pi = 3.141592653589793;
  static double sin(double x) => _sinTaylor(x);
  static double _sinTaylor(double x) {
    const pi2 = 6.283185307179586;
    x = x % pi2;
    double term = x;
    double sum = x;
    final xx = x * x;
    term *= -xx / (2 * 3);
    sum += term;
    term *= -xx / (4 * 5);
    sum += term;
    term *= -xx / (6 * 7);
    sum += term;
    term *= -xx / (8 * 9);
    sum += term;
    term *= -xx / (10 * 11);
    sum += term;
    return sum;
  }
}

// ============================================================================
// ShadowSplash — стартовый экран с новым flame-лоадером
// ============================================================================
class shadow_splash extends StatefulWidget {
  const shadow_splash({Key? key}) : super(key: key);

  @override
  State<shadow_splash> createState() => shadow_splash_state();
}

class shadow_splash_state extends State<shadow_splash> {
  final shadow_fcm_bridge shadow_fcm = shadow_fcm_bridge();
  bool shadow_once = false;
  Timer? shadow_fallback_timer;

  @override
  void initState() {
    super.initState();

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.black,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ));

    shadow_fcm.shadow_await_token((shadow_sig) => shadow_go(shadow_sig));
    shadow_fallback_timer = Timer(const Duration(seconds: 8), () => shadow_go(''));
  }

  void shadow_go(String shadow_sig) {
    if (shadow_once) return;
    shadow_once = true;
    shadow_fallback_timer?.cancel();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => shadow_harbor(shadow_signal: shadow_sig)),
    );
  }

  @override
  void dispose() {
    shadow_fallback_timer?.cancel();
    shadow_fcm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: const Stack(
        children: [
          Center(child: shadow_lion_mane_loader()),
        ],
      ),
    );
  }
}

// ============================================================================
// ShadowBosunViewModel + ShadowCourier — MVVM прослойка
// ============================================================================
class shadow_bosun_view_model with ChangeNotifier {
  final shadow_device shadow_dev;
  final shadow_appsflyer shadow_af;

  shadow_bosun_view_model({required this.shadow_dev, required this.shadow_af});

  Map<String, dynamic> shadow_device_payload(String? shadow_token) => shadow_dev.shadow_as_map(shadow_fcm: shadow_token);

  Map<String, dynamic> shadow_af_payload(String? shadow_token) => {
    "content": {
      "af_data": shadow_af.shadow_af_payload,
      "af_id": shadow_af.shadow_af_uid,
      "fb_app_name": "goldleo",
      "app_name": "goldleo",
      "deep": null,
      "bundle_identifier": "com.ghlopl.golleoturn.goldenleoturn",
      "app_version": "1.0.0",
      "apple_id": "6756060827",
      "fcm_token": shadow_token ?? "no_token",
      "device_id": shadow_dev.shadow_device_id ?? "no_device",
      "instance_id": shadow_dev.shadow_session_id ?? "no_instance",
      "platform": shadow_dev.shadow_platform ?? "no_type",
      "os_version": shadow_dev.shadow_os_version ?? "no_os",
      "app_version": shadow_dev.shadow_app_version ?? "no_app",
      "language": shadow_dev.shadow_language ?? "en",
      "timezone": shadow_dev.shadow_timezone ?? "UTC",
      "push_enabled": shadow_dev.shadow_push_enabled,
      "useruid": shadow_af.shadow_af_uid,
    },
  };
}

class shadow_courier {
  final shadow_bosun_view_model shadow_model;
  final InAppWebViewController Function() shadow_get_web;

  shadow_courier({required this.shadow_model, required this.shadow_get_web});

  Future<void> shadow_save_device_to_local_storage(String? shadow_token) async {
    final shadow_map = shadow_model.shadow_device_payload(shadow_token);
    await shadow_get_web().evaluateJavascript(source: '''
localStorage.setItem('app_data', JSON.stringify(${jsonEncode(shadow_map)}));
''');
  }

  Future<void> shadow_send_raw_to_web(String? shadow_token) async {
    final shadow_payload = shadow_model.shadow_af_payload(shadow_token);
    final shadow_json = jsonEncode(shadow_payload);
    shadow_barrel().shadow_logr.shadow_info("SendRawData: $shadow_json");
    await shadow_get_web().evaluateJavascript(source: "sendRawData(${jsonEncode(shadow_json)});");
  }
}

// ============================================================================
// Переходы/статистика — тень
// ============================================================================
Future<String> shadow_resolve_final_url(String shadow_start, {int shadow_max_hops = 10}) async {
  final shadow_client = HttpClient();

  try {
    var shadow_current = Uri.parse(shadow_start);
    for (int shadow_i = 0; shadow_i < shadow_max_hops; shadow_i++) {
      final shadow_req = await shadow_client.getUrl(shadow_current);
      shadow_req.followRedirects = false;
      final shadow_res = await shadow_req.close();
      if (shadow_res.isRedirect) {
        final shadow_loc = shadow_res.headers.value(HttpHeaders.locationHeader);
        if (shadow_loc == null || shadow_loc.isEmpty) break;
        final shadow_next = Uri.parse(shadow_loc);
        shadow_current = shadow_next.hasScheme ? shadow_next : shadow_current.resolveUri(shadow_next);
        continue;
      }
      return shadow_current.toString();
    }
    return shadow_current.toString();
  } catch (e) {
    debugPrint("chartFinalUrl error: $e");
    return shadow_start;
  } finally {
    shadow_client.close(force: true);
  }
}

Future<void> shadow_post_stat({
  required String shadow_event,
  required int shadow_time_start,
  required String shadow_url,
  required int shadow_time_finish,
  required String shadow_app_sid,
  int? shadow_first_page_ts,
}) async {
  try {
    final shadow_final_url = await shadow_resolve_final_url(shadow_url);
    final shadow_payload = {
      "event": shadow_event,
      "timestart": shadow_time_start,
      "timefinsh": shadow_time_finish,
      "url": shadow_final_url,
      "appleID": "6756060827",
      "open_count": "$shadow_app_sid/$shadow_time_start",
    };

    print("loadingstatinsic $shadow_payload");
    final shadow_res = await http.post(
      Uri.parse("$shadow_const_stat_endpoint/$shadow_app_sid"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode(shadow_payload),
    );
    print(" ur _loaded$shadow_const_stat_endpoint/$shadow_app_sid");
    debugPrint("_postStat status=${shadow_res.statusCode} body=${shadow_res.body}");
  } catch (e) {
    debugPrint("_postStat error: $e");
  }
}

// ============================================================================
// ShadowHarbor — главный WebView
// ============================================================================
class shadow_harbor extends StatefulWidget {
  final String? shadow_signal;
  const shadow_harbor({super.key, required this.shadow_signal});

  @override
  State<shadow_harbor> createState() => shadow_harbor_state();
}

class shadow_harbor_state extends State<shadow_harbor> with WidgetsBindingObserver {
  late InAppWebViewController shadow_web_ctrl;
  bool shadow_busy = false;
  final String shadow_home = "https://adser.goldenleo.monster/";
  final shadow_device shadow_dev = shadow_device();
  final shadow_appsflyer shadow_af = shadow_appsflyer();

  int shadow_hatch = 0;
  DateTime? shadow_sleep_at;
  bool shadow_veil = false;
  double shadow_progress = 0.0;
  late Timer shadow_progress_timer;
  final int shadow_warm_seconds = 6;
  bool shadow_cover = true;

  bool shadow_loaded_once_sent = false;
  int? shadow_first_page_ts;

  shadow_courier? shadow_cour;
  shadow_bosun_view_model? shadow_bosun;

  String shadow_current_url = "";
  var shadow_start_load_ts = 0;

  final Set<String> shadow_schemes = {
    'tg', 'telegram',
    'whatsapp',
    'viber',
    'skype',
    'fb-messenger',
    'sgnl',
    'tel',
    'mailto',
    'bnl',
    'fb', 'instagram', 'twitter', 'x',
  };

  final Set<String> shadow_external_hosts = {
    't.me', 'telegram.me', 'telegram.dog',
    'wa.me', 'api.whatsapp.com', 'chat.whatsapp.com',
    'm.me',
    'signal.me',
    'bnl.com', 'www.bnl.com',
    'x.com', 'www.x.com',
    'twitter.com', 'www.twitter.com',
    'facebook.com', 'www.facebook.com', 'm.facebook.com',
    'instagram.com', 'www.instagram.com',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    shadow_first_page_ts = DateTime.now().millisecondsSinceEpoch;

    // убираем cover через 2 секунды
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => shadow_cover = false);
    });
    Future.delayed(const Duration(seconds: 7), () {
      if (!mounted) return;
      setState(() => shadow_veil = true);
    });

    shadow_boot();
  }

  Future<void> shadow_load_loaded_flag() async {
    final shadow_prefs = await SharedPreferences.getInstance();
    shadow_loaded_once_sent = shadow_prefs.getBool(shadow_const_loaded_once_key) ?? false;
  }

  Future<void> shadow_save_loaded_flag() async {
    final shadow_prefs = await SharedPreferences.getInstance();
    await shadow_prefs.setBool(shadow_const_loaded_once_key, true);
    shadow_loaded_once_sent = true;
  }

  Future<void> shadow_send_loaded_once({required String shadow_url, required int shadow_start}) async {
    if (shadow_loaded_once_sent) {
      print("Loaded already sent, skipping");
      return;
    }
    final shadow_now = DateTime.now().millisecondsSinceEpoch;
    await shadow_post_stat(
      shadow_event: "Loaded",
      shadow_time_start: shadow_start,
      shadow_time_finish: shadow_now,
      shadow_url: shadow_url,
      shadow_app_sid: shadow_af.shadow_af_uid,
      shadow_first_page_ts: shadow_first_page_ts,
    );
    await shadow_save_loaded_flag();
  }

  void shadow_boot() {
    shadow_warm_progress();
    shadow_bind_fcm();
    shadow_af.shadow_init(() => setState(() {}));
    shadow_bind_notification_channel();
    shadow_prepare_device();

    Future.delayed(const Duration(seconds: 6), () async {
      await shadow_push_device();
      await shadow_push_af();
    });
  }

  void shadow_bind_fcm() {
    FirebaseMessaging.onMessage.listen((shadow_msg) {
      final shadow_link = shadow_msg.data['uri'];
      if (shadow_link != null) {
        shadow_navigate(shadow_link.toString());
      } else {
        shadow_reset_home();
      }
    });
    FirebaseMessaging.onMessageOpenedApp.listen((shadow_msg) {
      final shadow_link = shadow_msg.data['uri'];
      if (shadow_link != null) {
        shadow_navigate(shadow_link.toString());
      } else {
        shadow_reset_home();
      }
    });
  }

  void shadow_bind_notification_channel() {
    MethodChannel('com.example.fcm/notification').setMethodCallHandler((shadow_call) async {
      if (shadow_call.method == "onNotificationTap") {
        final Map<String, dynamic> shadow_payload = Map<String, dynamic>.from(shadow_call.arguments);
        if (shadow_payload["uri"] != null && !shadow_payload["uri"].contains("Нет URI")) {
          // По заданию здесь ничего не делаем — поведение оставлено.

          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) =>gold_captain_deckload(shadow_payload["uri"].toString())),
                (route) => false,
          );
        }
      }
    });
  }

  Future<void> shadow_prepare_device() async {
    try {
      await shadow_dev.shadow_collect();
      await shadow_request_push_perms();
      shadow_bosun = shadow_bosun_view_model(shadow_dev: shadow_dev, shadow_af: shadow_af);
      shadow_cour = shadow_courier(shadow_model: shadow_bosun!, shadow_get_web: () => shadow_web_ctrl);
      await shadow_load_loaded_flag();
    } catch (e) {
      shadow_barrel().shadow_logr.shadow_error("prepare-quartermaster fail: $e");
    }
  }

  Future<void> shadow_request_push_perms() async {
    FirebaseMessaging shadow_fm = FirebaseMessaging.instance;
    await shadow_fm.requestPermission(alert: true, badge: true, sound: true);
  }

  void shadow_navigate(String shadow_link) async {
    if (mounted) {
      await shadow_web_ctrl.loadUrl(urlRequest: URLRequest(url: WebUri(shadow_link)));
    }
  }

  void shadow_reset_home() async {
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        shadow_web_ctrl.loadUrl(urlRequest: URLRequest(url: WebUri(shadow_home)));
      }
    });
  }

  Future<void> shadow_push_device() async {
    shadow_barrel().shadow_logr.shadow_info("TOKEN ship ${widget.shadow_signal}");
    if (!mounted) return;
    setState(() => shadow_busy = true);
    try {
      await shadow_cour?.shadow_save_device_to_local_storage(widget.shadow_signal);
    } finally {
      if (mounted) setState(() => shadow_busy = false);
    }
  }

  Future<void> shadow_push_af() async {
    await shadow_cour?.shadow_send_raw_to_web(widget.shadow_signal);
  }

  void shadow_warm_progress() {
    int shadow_t = 0;
    shadow_progress = 0.0;
    shadow_progress_timer = Timer.periodic(const Duration(milliseconds: 100), (shadow_timer) {
      if (!mounted) return;
      setState(() {
        shadow_t++;
        shadow_progress = shadow_t / (shadow_warm_seconds * 10);
        if (shadow_progress >= 1.0) {
          shadow_progress = 1.0;
          shadow_progress_timer.cancel();
        }
      });
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState shadow_state) {
    if (shadow_state == AppLifecycleState.paused) {
      shadow_sleep_at = DateTime.now();
    }
    if (shadow_state == AppLifecycleState.resumed) {
      if (Platform.isIOS && shadow_sleep_at != null) {
        final shadow_now = DateTime.now();
        final shadow_drift = shadow_now.difference(shadow_sleep_at!);
        if (shadow_drift > const Duration(minutes: 25)) {
          shadow_reboard();
        }
      }
      shadow_sleep_at = null;
    }
  }

  void shadow_reboard() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => shadow_harbor(shadow_signal: widget.shadow_signal)),
            (route) => false,
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    shadow_progress_timer.cancel();
    super.dispose();
  }

  bool shadow_looks_like_bare_email(Uri shadow_uri) {
    final shadow_scheme = shadow_uri.scheme;
    if (shadow_scheme.isNotEmpty) return false;
    final shadow_raw = shadow_uri.toString();
    return shadow_raw.contains('@') && !shadow_raw.contains(' ');
  }

  Uri shadow_make_mailto(Uri shadow_uri) {
    final shadow_full = shadow_uri.toString();
    final shadow_parts = shadow_full.split('?');
    final shadow_email = shadow_parts.first;
    final shadow_q = shadow_parts.length > 1 ? Uri.splitQueryString(shadow_parts[1]) : <String, String>{};
    return Uri(scheme: 'mailto', path: shadow_email, queryParameters: shadow_q.isEmpty ? null : shadow_q);
  }

  bool shadow_is_platformish(Uri shadow_u) {
    final shadow_scheme = shadow_u.scheme.toLowerCase();
    if (shadow_schemes.contains(shadow_scheme)) return true;

    if (shadow_scheme == 'http' || shadow_scheme == 'https') {
      final shadow_host = shadow_u.host.toLowerCase();
      if (shadow_external_hosts.contains(shadow_host)) return true;
      if (shadow_host.endsWith('t.me')) return true;
      if (shadow_host.endsWith('wa.me')) return true;
      if (shadow_host.endsWith('m.me')) return true;
      if (shadow_host.endsWith('signal.me')) return true;
      if (shadow_host.endsWith('x.com')) return true;
      if (shadow_host.endsWith('twitter.com')) return true;
      if (shadow_host.endsWith('facebook.com')) return true;
      if (shadow_host.endsWith('instagram.com')) return true;
    }
    return false;
  }

  Uri shadow_normalize_to_http(Uri shadow_u) {
    final shadow_s = shadow_u.scheme.toLowerCase();

    if (shadow_s == 'tg' || shadow_s == 'telegram') {
      final shadow_q = shadow_u.queryParameters;
      final shadow_domain = shadow_q['domain'];
      if (shadow_domain != null && shadow_domain.isNotEmpty) {
        return Uri.https('t.me', '/$shadow_domain', {if (shadow_q['start'] != null) 'start': shadow_q['start']!});
      }
      final shadow_path = shadow_u.path.isNotEmpty ? shadow_u.path : '';
      return Uri.https('t.me', '/$shadow_path', shadow_u.queryParameters.isEmpty ? null : shadow_u.queryParameters);
    }

    if ((shadow_s == 'http' || shadow_s == 'https') && shadow_u.host.toLowerCase().endsWith('t.me')) {
      return shadow_u;
    }

    if (shadow_s == 'viber') return shadow_u;

    if (shadow_s == 'whatsapp') {
      final shadow_q = shadow_u.queryParameters;
      final shadow_phone = shadow_q['phone'];
      final shadow_text = shadow_q['text'];
      if (shadow_phone != null && shadow_phone.isNotEmpty) {
        return Uri.https('wa.me', '/${shadow_only_digits(shadow_phone)}', {if (shadow_text != null && shadow_text.isNotEmpty) 'text': shadow_text});
      }
      return Uri.https('wa.me', '/', {if (shadow_text != null && shadow_text.isNotEmpty) 'text': shadow_text});
    }

    if ((shadow_s == 'http' || shadow_s == 'https') &&
        (shadow_u.host.toLowerCase().endsWith('wa.me') || shadow_u.host.toLowerCase().endsWith('whatsapp.com'))) {
      return shadow_u;
    }

    if (shadow_s == 'skype') return shadow_u;

    if (shadow_s == 'fb-messenger') {
      final shadow_path = shadow_u.pathSegments.isNotEmpty ? shadow_u.pathSegments.join('/') : '';
      final shadow_q = shadow_u.queryParameters;
      final shadow_id = shadow_q['id'] ?? shadow_q['user'] ?? shadow_path;
      if (shadow_id.isNotEmpty) {
        return Uri.https('m.me', '/$shadow_id', shadow_u.queryParameters.isEmpty ? null : shadow_u.queryParameters);
      }
      return Uri.https('m.me', '/', shadow_u.queryParameters.isEmpty ? null : shadow_u.queryParameters);
    }

    if (shadow_s == 'sgnl') {
      final shadow_q = shadow_u.queryParameters;
      final shadow_phone = shadow_q['phone'];
      final shadow_user = shadow_u.queryParameters['username'];
      if (shadow_phone != null && shadow_phone.isNotEmpty) return Uri.https('signal.me', '/#p/${shadow_only_digits(shadow_phone)}');
      if (shadow_user != null && shadow_user.isNotEmpty) return Uri.https('signal.me', '/#u/$shadow_user');
      final shadow_path = shadow_u.pathSegments.join('/');
      if (shadow_path.isNotEmpty) return Uri.https('signal.me', '/$shadow_path', shadow_u.queryParameters.isEmpty ? null : shadow_u.queryParameters);
      return shadow_u;
    }

    if (shadow_s == 'tel') {
      return Uri.parse('tel:${shadow_only_digits(shadow_u.path)}');
    }

    if (shadow_s == 'mailto') return shadow_u;

    if (shadow_s == 'bnl') {
      final shadow_new = shadow_u.path.isNotEmpty ? shadow_u.path : '';
      return Uri.https('bnl.com', '/$shadow_new', shadow_u.queryParameters.isEmpty ? null : shadow_u.queryParameters);
    }

    if ((shadow_s == 'http' || shadow_s == 'https')) {
      final shadow_host = shadow_u.host.toLowerCase();
      if (shadow_host.endsWith('x.com') ||
          shadow_host.endsWith('twitter.com') ||
          shadow_host.endsWith('facebook.com') ||
          shadow_host.startsWith('m.facebook.com') ||
          shadow_host.endsWith('instagram.com')) {
        return shadow_u;
      }
    }

    if (shadow_s == 'fb' || shadow_s == 'instagram' || shadow_s == 'twitter' || shadow_s == 'x') {
      return shadow_u;
    }

    return shadow_u;
  }

  Future<bool> shadow_open_mail(Uri shadow_mailto) async {
    final shadow_gmail = shadow_gmailize(shadow_mailto);
    return await shadow_open_web(shadow_gmail);
  }

  Uri shadow_gmailize(Uri shadow_m) {
    final shadow_q = shadow_m.queryParameters;
    final Map<String, String> shadow_params = <String, String>{
      'view': 'cm',
      'fs': '1',
      if (shadow_m.path.isNotEmpty) 'to': shadow_m.path,
      if ((shadow_q['subject'] ?? '').isNotEmpty) 'su': shadow_q['subject']!,
      if ((shadow_q['body'] ?? '').isNotEmpty) 'body': shadow_q['body']!,
      if ((shadow_q['cc'] ?? '').isNotEmpty) 'cc': shadow_q['cc']!,
      if ((shadow_q['bcc'] ?? '').isNotEmpty) 'bcc': shadow_q['bcc']!,
    };
    return Uri.https('mail.google.com', '/mail/', shadow_params);
  }

  Future<bool> shadow_open_web(Uri shadow_u) async {
    try {
      if (await launchUrl(shadow_u, mode: LaunchMode.inAppBrowserView)) return true;
      return await launchUrl(shadow_u, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('openInAppBrowser error: $e; url=$shadow_u');
      try {
        return await launchUrl(shadow_u, mode: LaunchMode.externalApplication);
      } catch (_) {
        return false;
      }
    }
  }

  String shadow_only_digits(String shadow_s) => shadow_s.replaceAll(RegExp(r'[^0-9+]'), '');

  @override
  Widget build(BuildContext context) {
    shadow_bind_notification_channel(); // повторная привязка на всякий случай

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            if (shadow_cover)
              const shadow_lion_mane_loader()
            else
              Container(
                color: Colors.black,
                child: Stack(
                  children: [
                    InAppWebView(
                      key: ValueKey(shadow_hatch),
                      initialSettings: InAppWebViewSettings(
                        javaScriptEnabled: true,
                        disableDefaultErrorPage: true,
                        mediaPlaybackRequiresUserGesture: false,
                        allowsInlineMediaPlayback: true,
                        allowsPictureInPictureMediaPlayback: true,
                        useOnDownloadStart: true,
                        javaScriptCanOpenWindowsAutomatically: true,
                        useShouldOverrideUrlLoading: true,
                        supportMultipleWindows: true,
                        transparentBackground: true,
                      ),
                      initialUrlRequest: URLRequest(url: WebUri(shadow_home)),
                      onWebViewCreated: (shadow_c) {
                        shadow_web_ctrl = shadow_c;

                        shadow_bosun ??= shadow_bosun_view_model(shadow_dev: shadow_dev, shadow_af: shadow_af);
                        shadow_cour ??= shadow_courier(shadow_model: shadow_bosun!, shadow_get_web: () => shadow_web_ctrl);

                        shadow_web_ctrl.addJavaScriptHandler(
                          handlerName: 'onServerResponse',
                          callback: (shadow_args) async {
                            final shadow_server = await shadow_start_unity_server(port: 8080);
                            try {

                              if( shadow_args[0]['savedata'].toString() == "false") {
                                print("Load True " +  shadow_args[0]['savedata'].toString());

                                Navigator.pushAndRemoveUntil(
                                  context,
                                  MaterialPageRoute(builder: (context) =>
                                      shadow_unity_webgl_app(
                                          server: shadow_server)),
                                      (route) => false,
                                );
                              }
                            } catch (_) {}
                            if (shadow_args.isEmpty) return null;
                            try {
                              return shadow_args.reduce((shadow_curr, shadow_next) => shadow_curr + shadow_next);
                            } catch (_) {
                              return shadow_args.first;
                            }
                          },
                        );
                      },
                      onLoadStart: (shadow_c, shadow_u) async {
                        setState(() {
                          shadow_start_load_ts = DateTime.now().millisecondsSinceEpoch;
                        });
                        setState(() => shadow_busy = true);
                        final shadow_v = shadow_u;
                        if (shadow_v != null) {
                          if (shadow_looks_like_bare_email(shadow_v)) {
                            try {
                              await shadow_c.stopLoading();
                            } catch (_) {}
                            final shadow_mailto = shadow_make_mailto(shadow_v);
                            await shadow_open_mail(shadow_mailto);
                            return;
                          }
                          final shadow_scheme = shadow_v.scheme.toLowerCase();
                          if (shadow_scheme != 'http' && shadow_scheme != 'https') {
                            try {
                              await shadow_c.stopLoading();
                            } catch (_) {}
                          }
                        }
                      },
                      onLoadError: (shadow_controller, shadow_url, shadow_code, shadow_message) async {
                        final shadow_now = DateTime.now().millisecondsSinceEpoch;
                        final shadow_ev = "InAppWebViewError(code=$shadow_code, message=$shadow_message)";
                        await shadow_post_stat(
                          shadow_event: shadow_ev,
                          shadow_time_start: shadow_now,
                          shadow_time_finish: shadow_now,
                          shadow_url: shadow_url?.toString() ?? '',
                          shadow_app_sid: shadow_af.shadow_af_uid,
                          shadow_first_page_ts: shadow_first_page_ts,
                        );
                        if (mounted) setState(() => shadow_busy = false);
                      },
                      onReceivedHttpError: (shadow_controller, shadow_request, shadow_error_response) async {
                        final shadow_now = DateTime.now().millisecondsSinceEpoch;
                        final shadow_ev = "HTTPError(status=${shadow_error_response.statusCode}, reason=${shadow_error_response.reasonPhrase})";
                        await shadow_post_stat(
                          shadow_event: shadow_ev,
                          shadow_time_start: shadow_now,
                          shadow_time_finish: shadow_now,
                          shadow_url: shadow_request.url?.toString() ?? '',
                          shadow_app_sid: shadow_af.shadow_af_uid,
                          shadow_first_page_ts: shadow_first_page_ts,
                        );
                      },
                      onReceivedError: (shadow_controller, shadow_request, shadow_error) async {
                        final shadow_now = DateTime.now().millisecondsSinceEpoch;
                        final shadow_desc = (shadow_error.description ?? '').toString();
                        final shadow_ev = "WebResourceError(code=${shadow_error}, message=$shadow_desc)";
                        await shadow_post_stat(
                          shadow_event: shadow_ev,
                          shadow_time_start: shadow_now,
                          shadow_time_finish: shadow_now,
                          shadow_url: shadow_request.url?.toString() ?? '',
                          shadow_app_sid: shadow_af.shadow_af_uid,
                          shadow_first_page_ts: shadow_first_page_ts,
                        );
                      },
                      onLoadStop: (shadow_c, shadow_u) async {
                        await shadow_c.evaluateJavascript(source: "console.log('Harbor up!');");
                        await shadow_push_device();
                        await shadow_push_af();

                        setState(() => shadow_current_url = shadow_u.toString());

                        Future.delayed(const Duration(seconds: 20), () {
                          shadow_send_loaded_once(shadow_url: shadow_current_url.toString(), shadow_start: shadow_start_load_ts);
                        });

                        if (mounted) setState(() => shadow_busy = false);
                      },
                      shouldOverrideUrlLoading: (shadow_c, shadow_action) async {
                        final shadow_uri = shadow_action.request.url;
                        if (shadow_uri == null) return NavigationActionPolicy.ALLOW;

                        if (shadow_looks_like_bare_email(shadow_uri)) {
                          final shadow_mailto = shadow_make_mailto(shadow_uri);
                          await shadow_open_mail(shadow_mailto);
                          return NavigationActionPolicy.CANCEL;
                        }

                        final shadow_scheme = shadow_uri.scheme.toLowerCase();

                        if (shadow_scheme == 'mailto') {
                          await shadow_open_mail(shadow_uri);
                          return NavigationActionPolicy.CANCEL;
                        }

                        if (shadow_scheme == 'tel') {
                          await launchUrl(shadow_uri, mode: LaunchMode.externalApplication);
                          return NavigationActionPolicy.CANCEL;
                        }

                        if (shadow_is_platformish(shadow_uri)) {
                          final shadow_web = shadow_normalize_to_http(shadow_uri);

                          final shadow_host = (shadow_web.host.isNotEmpty ? shadow_web.host : shadow_uri.host).toLowerCase();
                          final shadow_is_social =
                              shadow_host.endsWith('x.com') ||
                                  shadow_host.endsWith('twitter.com') ||
                                  shadow_host.endsWith('facebook.com') ||
                                  shadow_host.startsWith('m.facebook.com') ||
                                  shadow_host.endsWith('instagram.com') ||
                                  shadow_host.endsWith('t.me') ||
                                  shadow_host.endsWith('telegram.me') ||
                                  shadow_host.endsWith('telegram.dog');

                          if (shadow_is_social) {
                            await shadow_open_web(shadow_web.scheme == 'http' || shadow_web.scheme == 'https' ? shadow_web : shadow_uri);
                            return NavigationActionPolicy.CANCEL;
                          }

                          if (shadow_web.scheme == 'http' || shadow_web == shadow_uri) {
                            await shadow_open_web(shadow_web);
                          } else {
                            try {
                              if (await canLaunchUrl(shadow_uri)) {
                                await launchUrl(shadow_uri, mode: LaunchMode.externalApplication);
                              } else if (shadow_web != shadow_uri && (shadow_web.scheme == 'http' || shadow_web.scheme == 'https')) {
                                await shadow_open_web(shadow_web);
                              }
                            } catch (_) {}
                          }
                          return NavigationActionPolicy.CANCEL;
                        }

                        if (shadow_scheme != 'http' && shadow_scheme != 'https') {
                          return NavigationActionPolicy.CANCEL;
                        }

                        return NavigationActionPolicy.ALLOW;
                      },
                      onCreateWindow: (shadow_c, shadow_req) async {
                        final shadow_uri = shadow_req.request.url;
                        if (shadow_uri == null) return false;

                        if (shadow_looks_like_bare_email(shadow_uri)) {
                          final shadow_mailto = shadow_make_mailto(shadow_uri);
                          await shadow_open_mail(shadow_mailto);
                          return false;
                        }

                        final shadow_scheme = shadow_uri.scheme.toLowerCase();

                        if (shadow_scheme == 'mailto') {
                          await shadow_open_mail(shadow_uri);
                          return false;
                        }

                        if (shadow_scheme == 'tel') {
                          await launchUrl(shadow_uri, mode: LaunchMode.externalApplication);
                          return false;
                        }

                        if (shadow_is_platformish(shadow_uri)) {
                          final shadow_web = shadow_normalize_to_http(shadow_uri);

                          final shadow_host = (shadow_web.host.isNotEmpty ? shadow_web.host : shadow_uri.host).toLowerCase();
                          final shadow_is_social =
                              shadow_host.endsWith('x.com') ||
                                  shadow_host.endsWith('twitter.com') ||
                                  shadow_host.endsWith('facebook.com') ||
                                  shadow_host.startsWith('m.facebook.com') ||
                                  shadow_host.endsWith('instagram.com') ||
                                  shadow_host.endsWith('t.me') ||
                                  shadow_host.endsWith('telegram.me') ||
                                  shadow_host.endsWith('telegram.dog');

                          if (shadow_is_social) {
                            await shadow_open_web(shadow_web.scheme == 'http' || shadow_web.scheme == 'https' ? shadow_web : shadow_uri);
                            return false;
                          }

                          if (shadow_web.scheme == 'http' || shadow_web.scheme == 'https') {
                            await shadow_open_web(shadow_web);
                          } else {
                            try {
                              if (await canLaunchUrl(shadow_uri)) {
                                await launchUrl(shadow_uri, mode: LaunchMode.externalApplication);
                              } else if (shadow_web != shadow_uri && (shadow_web.scheme == 'http' || shadow_web.scheme == 'https')) {
                                await shadow_open_web(shadow_web);
                              }
                            } catch (_) {}
                          }
                          return false;
                        }

                        if (shadow_scheme == 'http' || shadow_scheme == 'https') {
                          shadow_c.loadUrl(urlRequest: URLRequest(url: shadow_uri));
                        }
                        return false;
                      },
                      onDownloadStartRequest: (shadow_c, shadow_req) async {
                        await shadow_open_web(shadow_req.url);
                      },
                    ),
                    Visibility(
                      visible: !shadow_veil,
                      child: const shadow_lion_mane_loader(),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// ShadowExternalDeck — отдельный WebView для внешней ссылки (из нотификаций)
// ============================================================================
class shadow_external_deck extends StatefulWidget with WidgetsBindingObserver {
  final String shadow_url;
  const shadow_external_deck(this.shadow_url, {super.key});

  @override
  State<shadow_external_deck> createState() => shadow_external_deck_state();
}

class shadow_external_deck_state extends State<shadow_external_deck> with WidgetsBindingObserver {
  late InAppWebViewController shadow_deck_ctrl;

  final Set<String> shadow_schemes = {
    'tg', 'telegram',
    'whatsapp',
    'viber',
    'skype',
    'fb-messenger',
    'sgnl',
    'tel',
    'mailto',
    'bnl',
    'fb', 'instagram', 'twitter', 'x',
  };

  final Set<String> shadow_external_hosts = {
    't.me', 'telegram.me', 'telegram.dog',
    'wa.me', 'api.whatsapp.com', 'chat.whatsapp.com',
    'm.me',
    'signal.me',
    'bnl.com', 'www.bnl.com',
    'x.com', 'www.x.com',
    'twitter.com', 'www.twitter.com',
    'facebook.com', 'www.facebook.com', 'm.facebook.com',
    'instagram.com', 'www.instagram.com',
  };

  bool shadow_looks_like_bare_email(Uri shadow_u) {
    final shadow_s = shadow_u.scheme;
    if (shadow_s.isNotEmpty) return false;
    final shadow_raw = shadow_u.toString();
    return shadow_raw.contains('@') && !shadow_raw.contains(' ');
  }

  Uri shadow_make_mailto(Uri shadow_u) {
    final shadow_full = shadow_u.toString();
    final shadow_parts = shadow_full.split('?');
    final shadow_email = shadow_parts.first;
    final shadow_q = shadow_parts.length > 1 ? Uri.splitQueryString(shadow_parts[1]) : <String, String>{};
    return Uri(scheme: 'mailto', path: shadow_email, queryParameters: shadow_q.isEmpty ? null : shadow_q);
  }

  bool shadow_is_platformish(Uri shadow_u) {
    final shadow_s = shadow_u.scheme.toLowerCase();
    if (shadow_schemes.contains(shadow_s)) return true;

    if (shadow_s == 'http' || shadow_s == 'https') {
      final shadow_h = shadow_u.host.toLowerCase();
      if (shadow_external_hosts.contains(shadow_h)) return true;
      if (shadow_h.endsWith('t.me')) return true;
      if (shadow_h.endsWith('wa.me')) return true;
      if (shadow_h.endsWith('m.me')) return true;
      if (shadow_h.endsWith('signal.me')) return true;
      if (shadow_h.endsWith('x.com')) return true;
      if (shadow_h.endsWith('twitter.com')) return true;
      if (shadow_h.endsWith('facebook.com')) return true;
      if (shadow_h.endsWith('instagram.com')) return true;
    }
    return false;
  }

  Uri shadow_normalize_to_http(Uri shadow_u) {
    final shadow_s = shadow_u.scheme.toLowerCase();

    if (shadow_s == 'tg' || shadow_s == 'telegram') {
      final shadow_q = shadow_u.queryParameters;
      final shadow_domain = shadow_q['domain'];
      if (shadow_domain != null && shadow_domain.isNotEmpty) {
        return Uri.https('t.me', '/$shadow_domain', {if (shadow_q['start'] != null) 'start': shadow_q['start']!});
      }
      final shadow_path = shadow_u.path.isNotEmpty ? shadow_u.path : '';
      return Uri.https('t.me', '/$shadow_path', shadow_u.queryParameters.isEmpty ? null : shadow_u.queryParameters);
    }

    if ((shadow_s == 'http' || shadow_s == 'https') && shadow_u.host.toLowerCase().endsWith('t.me')) {
      return shadow_u;
    }

    if (shadow_s == 'viber') return shadow_u;

    if (shadow_s == 'whatsapp') {
      final shadow_q = shadow_u.queryParameters;
      final shadow_phone = shadow_q['phone'];
      final shadow_text = shadow_q['text'];
      if (shadow_phone != null && shadow_phone.isNotEmpty) {
        return Uri.https('wa.me', '/${shadow_only_digits(shadow_phone)}', {if (shadow_text != null && shadow_text.isNotEmpty) 'text': shadow_text});
      }
      return Uri.https('wa.me', '/', {if (shadow_text != null && shadow_text.isNotEmpty) 'text': shadow_text});
    }

    if ((shadow_s == 'http' || shadow_s == 'https') &&
        (shadow_u.host.toLowerCase().endsWith('wa.me') || shadow_u.host.toLowerCase().endsWith('whatsapp.com'))) {
      return shadow_u;
    }

    if (shadow_s == 'skype') return shadow_u;

    if (shadow_s == 'fb-messenger') {
      final shadow_path = shadow_u.pathSegments.isNotEmpty ? shadow_u.pathSegments.join('/') : '';
      final shadow_q = shadow_u.queryParameters;
      final shadow_id = shadow_q['id'] ?? shadow_q['user'] ?? shadow_path;
      if (shadow_id.isNotEmpty) {
        return Uri.https('m.me', '/$shadow_id', shadow_u.queryParameters.isEmpty ? null : shadow_u.queryParameters);
      }
      return Uri.https('m.me', '/', shadow_u.queryParameters.isEmpty ? null : shadow_u.queryParameters);
    }

    if (shadow_s == 'sgnl') {
      final shadow_q = shadow_u.queryParameters;
      final shadow_ph = shadow_q['phone'];
      final shadow_un = shadow_u.queryParameters['username'];
      if (shadow_ph != null && shadow_ph.isNotEmpty) return Uri.https('signal.me', '/#p/${shadow_only_digits(shadow_ph)}');
      if (shadow_un != null && shadow_un.isNotEmpty) return Uri.https('signal.me', '/#u/$shadow_un');
      final shadow_path = shadow_u.pathSegments.join('/');
      if (shadow_path.isNotEmpty) return Uri.https('signal.me', '/$shadow_path', shadow_u.queryParameters.isEmpty ? null : shadow_u.queryParameters);
      return shadow_u;
    }

    if (shadow_s == 'tel') {
      return Uri.parse('tel:${shadow_only_digits(shadow_u.path)}');
    }

    if (shadow_s == 'mailto') return shadow_u;

    if (shadow_s == 'bnl') {
      final shadow_new_path = shadow_u.path.isNotEmpty ? shadow_u.path : '';
      return Uri.https('bnl.com', '/$shadow_new_path', shadow_u.queryParameters.isEmpty ? null : shadow_u.queryParameters);
    }

    if ((shadow_s == 'http' || shadow_s == 'https')) {
      final shadow_host = shadow_u.host.toLowerCase();
      if (shadow_host.endsWith('x.com') ||
          shadow_host.endsWith('twitter.com') ||
          shadow_host.endsWith('facebook.com') ||
          shadow_host.startsWith('m.facebook.com') ||
          shadow_host.endsWith('instagram.com')) {
        return shadow_u;
      }
    }

    if (shadow_s == 'fb' || shadow_s == 'instagram' || shadow_s == 'twitter' || shadow_s == 'x') {
      return shadow_u;
    }

    return shadow_u;
  }

  Future<bool> shadow_open_mail(Uri shadow_mailto) async {
    final shadow_gmail = shadow_gmailize(shadow_mailto);
    return await shadow_open_web(shadow_gmail);
  }

  Uri shadow_gmailize(Uri shadow_m) {
    final shadow_q = shadow_m.queryParameters;
    final Map<String, String> shadow_params = <String, String>{
      'view': 'cm',
      'fs': '1',
      if (shadow_m.path.isNotEmpty) 'to': shadow_m.path,
      if ((shadow_q['subject'] ?? '').isNotEmpty) 'su': shadow_q['subject']!,
      if ((shadow_q['body'] ?? '').isNotEmpty) 'body': shadow_q['body']!,
      if ((shadow_q['cc'] ?? '').isNotEmpty) 'cc': shadow_q['cc']!,
      if ((shadow_q['bcc'] ?? '').isNotEmpty) 'bcc': shadow_q['bcc']!,
    };
    return Uri.https('mail.google.com', '/mail/', shadow_params);
  }

  Future<bool> shadow_open_web(Uri shadow_u) async {
    try {
      if (await launchUrl(shadow_u, mode: LaunchMode.inAppBrowserView)) return true;
      return await launchUrl(shadow_u, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('openInAppBrowser error: $e; url=$shadow_u');
      try {
        return await launchUrl(shadow_u, mode: LaunchMode.externalApplication);
      } catch (_) {
        return false;
      }
    }
  }

  String shadow_only_digits(String shadow_s) => shadow_s.replaceAll(RegExp(r'[^0-9+]'), '');

  @override
  Widget build(BuildContext context) {
    final shadow_dark = MediaQuery.of(context).platformBrightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: shadow_dark ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: InAppWebView(
          initialSettings: InAppWebViewSettings(
            javaScriptEnabled: true,
            disableDefaultErrorPage: true,
            mediaPlaybackRequiresUserGesture: false,
            allowsInlineMediaPlayback: true,
            allowsPictureInPictureMediaPlayback: true,
            useOnDownloadStart: true,
            javaScriptCanOpenWindowsAutomatically: true,
            useShouldOverrideUrlLoading: true,
            supportMultipleWindows: true,
          ),
          initialUrlRequest: URLRequest(url: WebUri(widget.shadow_url)),
          onWebViewCreated: (shadow_c) => shadow_deck_ctrl = shadow_c,
          shouldOverrideUrlLoading: (shadow_c, shadow_action) async {
            final shadow_uri = shadow_action.request.url;
            if (shadow_uri == null) return NavigationActionPolicy.ALLOW;

            if (shadow_looks_like_bare_email(shadow_uri)) {
              final shadow_mailto = shadow_make_mailto(shadow_uri);
              await shadow_open_mail(shadow_mailto);
              return NavigationActionPolicy.CANCEL;
            }

            final shadow_scheme = shadow_uri.scheme.toLowerCase();

            if (shadow_scheme == 'mailto') {
              await shadow_open_mail(shadow_uri);
              return NavigationActionPolicy.CANCEL;
            }

            if (shadow_scheme == 'tel') {
              await launchUrl(shadow_uri, mode: LaunchMode.externalApplication);
              return NavigationActionPolicy.CANCEL;
            }

            if (shadow_is_platformish(shadow_uri)) {
              final shadow_web = shadow_normalize_to_http(shadow_uri);

              final shadow_host = (shadow_web.host.isNotEmpty ? shadow_web.host : shadow_uri.host).toLowerCase();
              final shadow_is_social =
                  shadow_host.endsWith('x.com') ||
                      shadow_host.endsWith('twitter.com') ||
                      shadow_host.endsWith('facebook.com') ||
                      shadow_host.startsWith('m.facebook.com') ||
                      shadow_host.endsWith('instagram.com') ||
                      shadow_host.endsWith('t.me') ||
                      shadow_host.endsWith('telegram.me') ||
                      shadow_host.endsWith('telegram.dog');

              if (shadow_is_social) {
                await shadow_open_web(shadow_web.scheme == 'http' || shadow_web.scheme == 'https' ? shadow_web : shadow_uri);
                return NavigationActionPolicy.CANCEL;
              }

              if (shadow_web.scheme == 'http' || shadow_web == shadow_uri) {
                await shadow_open_web(shadow_web);
              } else {
                try {
                  if (await canLaunchUrl(shadow_uri)) {
                    await launchUrl(shadow_uri, mode: LaunchMode.externalApplication);
                  } else if (shadow_web != shadow_uri && (shadow_web.scheme == 'http' || shadow_web.scheme == 'https')) {
                    await shadow_open_web(shadow_web);
                  }
                } catch (_) {}
              }
              return NavigationActionPolicy.CANCEL;
            }

            if (shadow_scheme != 'http' && shadow_scheme != 'https') {
              return NavigationActionPolicy.CANCEL;
            }

            return NavigationActionPolicy.ALLOW;
          },
          onCreateWindow: (shadow_c, shadow_req) async {
            final shadow_uri = shadow_req.request.url;
            if (shadow_uri == null) return false;

            if (shadow_looks_like_bare_email(shadow_uri)) {
              final shadow_mailto = shadow_make_mailto(shadow_uri);
              await shadow_open_mail(shadow_mailto);
              return false;
            }

            final shadow_scheme = shadow_uri.scheme.toLowerCase();

            if (shadow_scheme == 'mailto') {
              await shadow_open_mail(shadow_uri);
              return false;
            }

            if (shadow_scheme == 'tel') {
              await launchUrl(shadow_uri, mode: LaunchMode.externalApplication);
              return false;
            }

            if (shadow_is_platformish(shadow_uri)) {
              final shadow_web = shadow_normalize_to_http(shadow_uri);

              final shadow_host = (shadow_web.host.isNotEmpty ? shadow_web.host : shadow_uri.host).toLowerCase();
              final shadow_is_social =
                  shadow_host.endsWith('x.com') ||
                      shadow_host.endsWith('twitter.com') ||
                      shadow_host.endsWith('facebook.com') ||
                      shadow_host.startsWith('m.facebook.com') ||
                      shadow_host.endsWith('instagram.com') ||
                      shadow_host.endsWith('t.me') ||
                      shadow_host.endsWith('telegram.me') ||
                      shadow_host.endsWith('telegram.dog');

              if (shadow_is_social) {
                await shadow_open_web(shadow_web.scheme == 'http' || shadow_web.scheme == 'https' ? shadow_web : shadow_uri);
                return false;
              }

              if (shadow_web.scheme == 'http' || shadow_web.scheme == 'https') {
                await shadow_open_web(shadow_web);
              } else {
                try {
                  if (await canLaunchUrl(shadow_uri)) {
                    await launchUrl(shadow_uri, mode: LaunchMode.externalApplication);
                  } else if (shadow_web != shadow_uri && (shadow_web.scheme == 'http' || shadow_web.scheme == 'https')) {
                    await shadow_open_web(shadow_web);
                  }
                } catch (_) {}
              }
              return false;
            }

            if (shadow_scheme == 'http' || shadow_scheme == 'https') {
              shadow_c.loadUrl(urlRequest: URLRequest(url: shadow_uri));
            }
            return false;
          },
          onDownloadStartRequest: (shadow_c, shadow_req) async {
            await shadow_open_web(shadow_req.url);
          },
        ),
      ),
    );
  }
}

// ============================================================================
// Unity локальный сервер ассетов + WebGL вью — переименовано в shadow_ стиль
// ============================================================================
Future<shadow_unity_asset_server> shadow_start_unity_server({required int port}) async {
  final manifest_json = await rootBundle.loadString('AssetManifest.json');
  final manifest = Map<String, dynamic>.from(json.decode(manifest_json));
  final available_assets = manifest.keys.toSet();

  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  debugPrint('Unity asset server listening on http://localhost:$port');

  server.listen((HttpRequest request) async {
    final original_path = request.uri.path == '/' ? '/unity/index.html' : request.uri.path;
    final decoded_path = Uri.decodeComponent(original_path);

    final asset_candidates = <String>[
      'assets$decoded_path',
      if (decoded_path.endsWith('.data')) 'assets${decoded_path}.unityweb',
      if (decoded_path.endsWith('.wasm')) 'assets${decoded_path}.unityweb',
      if (decoded_path.endsWith('.js')) 'assets${decoded_path}.unityweb',
    ];

    ByteData? byte_data;
    String? hit_path;

    for (final candidate in asset_candidates) {
      if (available_assets.contains(candidate)) {
        hit_path = candidate;
        byte_data = await rootBundle.load(candidate);
        break;
      }
    }

    if (byte_data == null) {
      debugPrint('404 -> $decoded_path (candidates: $asset_candidates)');
      request.response.statusCode = HttpStatus.notFound;
      request.response.write('Not found: $decoded_path');
      await request.response.close();
      return;
    }

    final headers = request.response.headers;
    headers.set(HttpHeaders.cacheControlHeader, 'public, max-age=31536000');

    void add_encoding(String encoding) {
      headers.add(HttpHeaders.contentEncodingHeader, encoding);
    }

    if (hit_path!.endsWith('.html')) {
      headers.contentType = ContentType.html;
    } else if (hit_path.endsWith('.js') || hit_path.endsWith('.js.unityweb')) {
      headers.contentType = ContentType('application', 'javascript', charset: 'utf-8');
    } else if (hit_path.endsWith('.css')) {
      headers.contentType = ContentType('text', 'css', charset: 'utf-8');
    } else if (hit_path.endsWith('.wasm') || hit_path.endsWith('.wasm.unityweb')) {
      headers.contentType = ContentType('application', 'wasm');
    } else if (hit_path.endsWith('.data') || hit_path.endsWith('.data.unityweb')) {
      headers.contentType = ContentType('application', 'octet-stream');
    } else {
      headers.contentType = ContentType.binary;
    }

    if (hit_path.endsWith('.unityweb')) {
      add_encoding('gzip'); // или 'br', если билд в Brotli
    }

    debugPrint('200 <- $decoded_path (served: $hit_path)');
    request.response.add(byte_data.buffer.asUint8List());
    await request.response.close();
  });

  return shadow_unity_asset_server(server);
}

class shadow_unity_webgl_app extends StatelessWidget {
  const shadow_unity_webgl_app({super.key, required this.server});
  final shadow_unity_asset_server server;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Unity WebGL (assets)',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.indigo),
      home: shadow_unity_webgl_page(server: server),
    );
  }
}

class shadow_unity_webgl_page extends StatefulWidget {
  const shadow_unity_webgl_page({super.key, required this.server});
  final shadow_unity_asset_server server;

  @override
  State<shadow_unity_webgl_page> createState() => _shadow_unity_webgl_page_state();
}

class _shadow_unity_webgl_page_state extends State<shadow_unity_webgl_page> {
  InAppWebViewController? shadow_controller;
  double shadow_progress = 0;

  @override
  void dispose() {
    widget.server.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unity_url = WebUri('http://localhost:${widget.server.port}/unity/index.html');

    return Scaffold(
      body: InAppWebView(
        initialUrlRequest: URLRequest(url: unity_url),
        initialSettings: InAppWebViewSettings(
          javaScriptEnabled: true,
          mediaPlaybackRequiresUserGesture: false,
          useHybridComposition: true,
        ),
        onWebViewCreated: (ctrl) => shadow_controller = ctrl,
        onProgressChanged: (_, value) => setState(() => shadow_progress = value / 100),
        onConsoleMessage: (_, msg) => debugPrint('WebView console: $msg'),
        onLoadError: (_, url, code, msg) => debugPrint('Load error [$code] $msg for $url'),
      ),
    );
  }
}

class shadow_unity_asset_server {
  shadow_unity_asset_server(this._server);
  final HttpServer _server;
  int get port => _server.port;

  Future<void> stop() async => _server.close(force: true);
}

// ============================================================================
// main()
// ============================================================================
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(shadow_on_background_message);

  if (Platform.isAndroid) {
    await InAppWebViewController.setWebContentsDebuggingEnabled(true);
  }
  tz_data.initializeTimeZones();

  runApp(
    p.MultiProvider(
      providers: [
        shadow_appsflyer_provider,
      ],
      child: r.ProviderScope(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: const shadow_splash(),
        ),
      ),
    ),
  );
}