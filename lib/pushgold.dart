// -----------------------------------------------------------------------------
// Gold-flavored refactor (snake_case): все классы и переменные в машинном стиле
// ВАЖНО: строки в "..." и '...' не изменялись.
// -----------------------------------------------------------------------------

import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart' show AppsFlyerOptions, AppsflyerSdk;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodCall, MethodChannel, SystemUiOverlayStyle;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

// Предполагаемые новые имена экранов в main.dart
import 'main.dart' show SpiritMafiaHarbor, SpiritCaptainHarbor, CaptainHarbor, CaptainDeck, captain_harbor, shadow_harbor;

// ============================================================================
// Паттерны/инфраструктура (gold edition, snake_case)
// ============================================================================

class gold_black_box {
  const gold_black_box();
  void gold_log(Object msg) => debugPrint('[GoldBlackBox] $msg');
  void gold_warn(Object msg) => debugPrint('[GoldBlackBox/WARN] $msg');
  void gold_err(Object msg) => debugPrint('[GoldBlackBox/ERR] $msg');
}

class gold_rum_chest {
  static final gold_rum_chest _gold_single = gold_rum_chest._gold();
  gold_rum_chest._gold();
  factory gold_rum_chest() => _gold_single;

  final gold_black_box gold_box = const gold_black_box();
}

/// Утилиты маршрутов/почты (Gold Sextant)
class gold_sextant_kit {
  // Похоже ли на голый e-mail (без схемы)
  static bool looks_like_bare_mail(Uri gold_uri) {
    final s = gold_uri.scheme;
    if (s.isNotEmpty) return false;
    final raw = gold_uri.toString();
    return raw.contains('@') && !raw.contains(' ');
  }

  // Превращает "bare" или обычный URL в mailto:
  static Uri to_mailto(Uri gold_uri) {
    final full = gold_uri.toString();
    final bits = full.split('?');
    final who = bits.first;
    final qp = bits.length > 1 ? Uri.splitQueryString(bits[1]) : <String, String>{};
    return Uri(
      scheme: 'mailto',
      path: who,
      queryParameters: qp.isEmpty ? null : qp,
    );
  }

  // Делает Gmail compose-ссылку
  static Uri gmailize(Uri gold_mailto) {
    final qp = gold_mailto.queryParameters;
    final params = <String, String>{
      'view': 'cm',
      'fs': '1',
      if (gold_mailto.path.isNotEmpty) 'to': gold_mailto.path,
      if ((qp['subject'] ?? '').isNotEmpty) 'su': qp['subject']!,
      if ((qp['body'] ?? '').isNotEmpty) 'body': qp['body']!,
      if ((qp['cc'] ?? '').isNotEmpty) 'cc': qp['cc']!,
      if ((qp['bcc'] ?? '').isNotEmpty) 'bcc': qp['bcc']!,
    };
    return Uri.https('mail.google.com', '/mail/', params);
  }

  static String just_digits(String s) => s.replaceAll(RegExp(r'[^0-9+]'), '');
}

/// Сервис открытия внешних ссылок/протоколов (Gold Messenger)
class gold_parrot_signal {
  static Future<bool> open(Uri gold_uri) async {
    try {
      if (await launchUrl(gold_uri, mode: LaunchMode.inAppBrowserView)) return true;
      return await launchUrl(gold_uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('GoldParrotSignal error: $e; url=$gold_uri');
      try {
        return await launchUrl(gold_uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        return false;
      }
    }
  }
}

// ============================================================================
// FCM Background Handler — золотой попугай
// ============================================================================
@pragma('vm:entry-point')
Future<void> gold_bg_parrot(RemoteMessage gold_bottle) async {
  debugPrint("Spirit Bottle ID: ${gold_bottle.messageId}");
  debugPrint("Spirit Bottle Data: ${gold_bottle.data}");
}

// ============================================================================
// Виджет-каюта с webview — gold_captain_deckload
// ============================================================================
class gold_captain_deckload extends StatefulWidget with WidgetsBindingObserver {
  String gold_sea_route;
  gold_captain_deckload(this.gold_sea_route, {super.key});

  @override
  State<gold_captain_deckload> createState() => _gold_captain_deckload_state(gold_sea_route);
}

class _gold_captain_deckload_state extends State<gold_captain_deckload> with WidgetsBindingObserver {
  _gold_captain_deckload_state(this._gold_current_route);

  final gold_rum_chest _gold_rum = gold_rum_chest();

  late InAppWebViewController _gold_helm; // штурвал
  String? _gold_parrot_token; // FCM token
  String? _gold_ship_id; // device id
  String? _gold_ship_build; // os build
  String? _gold_ship_kind; // android/ios
  String? _gold_ship_os; // locale/lang
  String? _gold_app_sextant; // timezone
  bool _gold_cannon_armed = true; // push enabled
  bool _gold_crew_busy = false;
  var _gold_gate_open = true;
  String _gold_current_route;
  DateTime? _gold_last_dock_time;

  // Внешние гавани (tg/wa/bnl)
  final Set<String> _gold_harbor_hosts = {
    't.me', 'telegram.me', 'telegram.dog',
    'wa.me', 'api.whatsapp.com', 'chat.whatsapp.com',
    'bnl.com', 'www.bnl.com',
  };
  final Set<String> _gold_harbor_schemes = {'tg', 'telegram', 'whatsapp', 'bnl'};

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
    FirebaseMessaging.onBackgroundMessage(gold_bg_parrot);

    _gold_rig_parrot_fcm();
    _gold_scan_ship_gizmo();
    _gold_wire_foredeck_fcm();
    _gold_bind_bell();

    Future.delayed(const Duration(seconds: 2), () {});
    Future.delayed(const Duration(seconds: 6), () {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState gold_tide) {
    if (gold_tide == AppLifecycleState.paused) {
      _gold_last_dock_time = DateTime.now();
    }
    if (gold_tide == AppLifecycleState.resumed) {
      if (Platform.isIOS && _gold_last_dock_time != null) {
        final now = DateTime.now();
        final drift = now.difference(_gold_last_dock_time!);
        if (drift > const Duration(minutes: 25)) {
          _gold_hard_reload_to_harbor();
        }
      }
      _gold_last_dock_time = null;
    }
  }

  void _gold_hard_reload_to_harbor() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => shadow_harbor(shadow_signal: '',)),
            (route) => false,
      );
    });
  }

  // --------------------------------------------------------------------------
  // Каналы связи
  // --------------------------------------------------------------------------
  void _gold_wire_foredeck_fcm() {
    FirebaseMessaging.onMessage.listen((RemoteMessage gold_bottle) {
      if (gold_bottle.data['uri'] != null) {
        _gold_sail_to(gold_bottle.data['uri'].toString());
      } else {
        _gold_return_to_course();
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage gold_bottle) {
      if (gold_bottle.data['uri'] != null) {
        _gold_sail_to(gold_bottle.data['uri'].toString());
      } else {
        _gold_return_to_course();
      }
    });
  }

  void _gold_sail_to(String gold_new_lane) async {
    await _gold_helm.loadUrl(urlRequest: URLRequest(url: WebUri(gold_new_lane)));
  }

  void _gold_return_to_course() async {
    Future.delayed(const Duration(seconds: 3), () {
      _gold_helm.loadUrl(urlRequest: URLRequest(url: WebUri(_gold_current_route)));
    });
  }

  Future<void> _gold_rig_parrot_fcm() async {
    FirebaseMessaging gold_deck = FirebaseMessaging.instance;
    await gold_deck.requestPermission(alert: true, badge: true, sound: true);
    _gold_parrot_token = await gold_deck.getToken();
  }

  // --------------------------------------------------------------------------
  // Досье корабля
  // --------------------------------------------------------------------------
  Future<void> _gold_scan_ship_gizmo() async {
    try {
      final gold_spy = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final a = await gold_spy.androidInfo;
        _gold_ship_id = a.id;
        _gold_ship_kind = "android";
        _gold_ship_build = a.version.release;
      } else if (Platform.isIOS) {
        final i = await gold_spy.iosInfo;
        _gold_ship_id = i.identifierForVendor;
        _gold_ship_kind = "ios";
        _gold_ship_build = i.systemVersion;
      }
      final gold_pkg = await PackageInfo.fromPlatform();
      _gold_ship_os = Platform.localeName.split('_')[0];
      _gold_app_sextant = timezone.local.name;
    } catch (e) {
      debugPrint("Spirit Ship Gizmo Error: $e");
    }
  }

  void _gold_bind_bell() {
    MethodChannel('com.example.fcm/notification').setMethodCallHandler((call) async {
      if (call.method == "onNotificationTap") {
        final Map<String, dynamic> payload = Map<String, dynamic>.from(call.arguments);
        if (payload["uri"] != null && !payload["uri"].contains("Нет URI")) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => gold_captain_deckload(payload["uri"].toString())),
                (route) => false,
          );
        }
      }
    });
  }

  // --------------------------------------------------------------------------
  // Построение UI
  // --------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    _gold_bind_bell(); // повторная привязка

    final gold_is_night = MediaQuery.of(context).platformBrightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: gold_is_night ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            InAppWebView(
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
              initialUrlRequest: URLRequest(url: WebUri(_gold_current_route)),
              onWebViewCreated: (gold_controller) {
                _gold_helm = gold_controller;

                _gold_helm.addJavaScriptHandler(
                  handlerName: 'onServerResponse',
                  callback: (gold_args) {
                    _gold_rum.gold_box.gold_log("JS Args: $gold_args");
                    try {
                      return gold_args.reduce((v, e) => v + e);
                    } catch (_) {
                      return gold_args.toString();
                    }
                  },
                );
              },
              onLoadStart: (gold_controller, gold_uri) async {
                if (gold_uri != null) {
                  if (gold_sextant_kit.looks_like_bare_mail(gold_uri)) {
                    try {
                      await gold_controller.stopLoading();
                    } catch (_) {}
                    final mailto = gold_sextant_kit.to_mailto(gold_uri);
                    await gold_parrot_signal.open(gold_sextant_kit.gmailize(mailto));
                    return;
                  }
                  final s = gold_uri.scheme.toLowerCase();
                  if (s != 'http' && s != 'https') {
                    try {
                      await gold_controller.stopLoading();
                    } catch (_) {}
                  }
                }
              },
              onLoadStop: (gold_controller, gold_uri) async {
                await gold_controller.evaluateJavascript(source: "console.log('Ahoy from JS!');");
              },
              shouldOverrideUrlLoading: (gold_controller, gold_nav) async {
                final gold_uri = gold_nav.request.url;
                if (gold_uri == null) return NavigationActionPolicy.ALLOW;

                if (gold_sextant_kit.looks_like_bare_mail(gold_uri)) {
                  final mailto = gold_sextant_kit.to_mailto(gold_uri);
                  await gold_parrot_signal.open(gold_sextant_kit.gmailize(mailto));
                  return NavigationActionPolicy.CANCEL;
                }

                final sch = gold_uri.scheme.toLowerCase();
                if (sch == 'mailto') {
                  await gold_parrot_signal.open(gold_sextant_kit.gmailize(gold_uri));
                  return NavigationActionPolicy.CANCEL;
                }

                if (_gold_is_outer_harbor(gold_uri)) {
                  await gold_parrot_signal.open(_gold_map_outer_to_http(gold_uri));
                  return NavigationActionPolicy.CANCEL;
                }

                if (sch != 'http' && sch != 'https') {
                  return NavigationActionPolicy.CANCEL;
                }
                return NavigationActionPolicy.ALLOW;
              },
              onCreateWindow: (gold_controller, gold_req) async {
                final u = gold_req.request.url;
                if (u == null) return false;

                if (gold_sextant_kit.looks_like_bare_mail(u)) {
                  final m = gold_sextant_kit.to_mailto(u);
                  await gold_parrot_signal.open(gold_sextant_kit.gmailize(m));
                  return false;
                }

                final sch = u.scheme.toLowerCase();
                if (sch == 'mailto') {
                  await gold_parrot_signal.open(gold_sextant_kit.gmailize(u));
                  return false;
                }

                if (_gold_is_outer_harbor(u)) {
                  await gold_parrot_signal.open(_gold_map_outer_to_http(u));
                  return false;
                }

                if (sch == 'http' || sch == 'https') {
                  gold_controller.loadUrl(urlRequest: URLRequest(url: u));
                }
                return false;
              },
            ),

            if (_gold_crew_busy)
              Positioned.fill(
                child: Container(
                  color: Colors.black87,
                  child: Center(
                    child: CircularProgressIndicator(
                      backgroundColor: Colors.grey.shade800,
                      valueColor: const AlwaysStoppedAnimation<Color>(Colors.amber),
                      strokeWidth: 6,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ========================================================================
  // Золотые утилиты маршрутов (протоколы/внешние гавани)
  // ========================================================================
  bool _gold_is_outer_harbor(Uri gold_uri) {
    final sch = gold_uri.scheme.toLowerCase();
    if (_gold_harbor_schemes.contains(sch)) return true;

    if (sch == 'http' || sch == 'https') {
      final h = gold_uri.host.toLowerCase();
      if (_gold_harbor_hosts.contains(h)) return true;
    }
    return false;
  }

  Uri _gold_map_outer_to_http(Uri gold_uri) {
    final sch = gold_uri.scheme.toLowerCase();

    if (sch == 'tg' || sch == 'telegram') {
      final qp = gold_uri.queryParameters;
      final domain = qp['domain'];
      if (domain != null && domain.isNotEmpty) {
        return Uri.https('t.me', '/$domain', {
          if (qp['start'] != null) 'start': qp['start']!,
        });
      }
      final path = gold_uri.path.isNotEmpty ? gold_uri.path : '';
      return Uri.https('t.me', '/$path', qp.isEmpty ? null : qp);
    }

    if (sch == 'whatsapp') {
      final qp = gold_uri.queryParameters;
      final phone = qp['phone'];
      final text = qp['text'];
      if (phone != null && phone.isNotEmpty) {
        return Uri.https('wa.me', '/${gold_sextant_kit.just_digits(phone)}', {
          if (text != null && text.isNotEmpty) 'text': text,
        });
      }
      return Uri.https('wa.me', '/', {if (text != null && text.isNotEmpty) 'text': text});
    }

    if (sch == 'bnl') {
      final new_path = gold_uri.path.isNotEmpty ? gold_uri.path : '';
      return Uri.https('bnl.com', '/$new_path', gold_uri.queryParameters.isEmpty ? null : gold_uri.queryParameters);
    }

    return gold_uri;
  }
}