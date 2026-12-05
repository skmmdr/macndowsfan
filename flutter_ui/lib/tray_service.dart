// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:tray_manager/legacy.dart';
import 'package:window_manager/legacy.dart';

import 'controller.dart';
import 'models.dart';

/// Keeps the app alive in the notification area. The native runner hides the
/// window on WM_CLOSE; this service owns the tray icon/menu and performs the
/// real quit (restoring firmware fan control first).
class TrayService with TrayListener {
  TrayService(this.controller, {this.beforeQuit});

  static const MethodChannel _windowChannel = MethodChannel(
    'macndowsfan/window',
  );

  final MonitorController controller;
  final Future<void> Function()? beforeQuit;

  bool _quitting = false;
  bool _disposed = false;
  bool _listenersAttached = false;
  bool _trayDestroyed = false;
  Future<void>? _initialization;
  int _lastTooltip = 0;

  Future<void> init() {
    if (_disposed) return Future<void>.value();
    return _initialization ??= _init();
  }

  Future<void> _init() async {
    _log('init start');
    try {
      await trayManager.setIcon('assets/macndowsfan.png');
      if (_disposed || _quitting) return;
      await trayManager.setToolTip('macndowsfan');
      if (_disposed || _quitting) return;
      await trayManager.setContextMenu(
        Menu(
          items: [
            MenuItem(key: 'show', label: 'Open macndowsfan'),
            MenuItem.separator(),
            MenuItem(key: 'auto', label: 'Restore automatic'),
            MenuItem.separator(),
            MenuItem(key: 'quit', label: 'Quit macndowsfan'),
          ],
        ),
      );
      if (_disposed || _quitting) return;

      _listenersAttached = true;
      trayManager.addListener(this);
      controller.addListener(_updateTooltip);
      _updateTooltip();
      _log('tray ready');
    } catch (_) {
      _detachListeners();
      await _destroyTray();
      rethrow;
    }
  }

  void _detachListeners() {
    if (!_listenersAttached) return;
    _listenersAttached = false;
    controller.removeListener(_updateTooltip);
    trayManager.removeListener(this);
  }

  Future<void> _destroyTray() async {
    if (_trayDestroyed || _initialization == null) return;
    _trayDestroyed = true;
    try {
      await trayManager.destroy();
    } catch (error) {
      _log('tray cleanup failed: $error');
    }
  }

  Future<void> _finishDisposal() async {
    // Let pending setup finish before destroying the shared native tray icon.
    try {
      await _initialization;
    } catch (_) {
      // Initialization already attempted cleanup.
    }
    await _destroyTray();
  }

  void _log(String message) {
    try {
      final appData = Platform.environment['APPDATA'];
      if (appData == null) return;
      final file = File('$appData\\MacndowsFan\\tray.log');
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        '${DateTime.now().toIso8601String()} $message\n',
        mode: FileMode.append,
        flush: true,
      );
    } catch (_) {
      // Logging must never break the tray.
    }
  }

  void _updateTooltip() {
    if (_disposed) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastTooltip < 2000) return;
    _lastTooltip = now;

    final fans = controller.snapshot.fans;
    if (fans.isEmpty) {
      unawaited(_setTooltip('macndowsfan'));
      return;
    }

    final fan = fans.first;
    final setting = controller.fanSetting(0);
    final mode = setting?.mode.label ?? 'Automatic';
    final rpm = fan.actual.isFinite ? fan.actual.round().toString() : '--';

    TempReading? hottest;
    for (final t in controller.snapshot.temps) {
      final v = t.value;
      if (v == null || !v.isFinite || v < 0 || v > 110) continue;
      if (hottest == null || v > hottest.value!) hottest = t;
    }

    final buffer = StringBuffer('macndowsfan | $rpm RPM | $mode');
    if (hottest != null) {
      buffer.write(
        ' | Hottest ${hottest.label} ${hottest.value!.toStringAsFixed(0)}°C (${hottest.key})',
      );
    }
    unawaited(_setTooltip(buffer.toString()));
  }

  Future<void> _setTooltip(String text) async {
    try {
      await trayManager.setToolTip(text);
    } catch (error) {
      _log('tray tooltip update failed: $error');
    }
  }

  @override
  void onTrayIconMouseDown() {
    unawaited(showWindow());
  }

  @override
  void onTrayIconRightMouseDown() {
    unawaited(trayManager.popUpContextMenu());
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    if (menuItem.key == 'show') {
      unawaited(showWindow());
    } else if (menuItem.key == 'auto') {
      controller.restoreAutomatic();
    } else if (menuItem.key == 'quit') {
      unawaited(quit());
    }
  }

  Future<void> showWindow() async {
    _log('show window');
    await windowManager.show();
    await windowManager.focus();
  }

  Future<void> hideToTray() async {
    _log('hide to tray');
    await windowManager.hide();
  }

  Future<void> quit() async {
    if (_quitting || _disposed) return;
    _quitting = true;
    _log('quit requested');

    try {
      await beforeQuit?.call();
    } catch (error) {
      _log('quit prefs flush failed: $error');
    }
    if (_disposed) return;
    if (!controller.prepareExit()) {
      _quitting = false;
      await showWindow();
      return;
    }
    _disposed = true;
    _detachListeners();
    await _finishDisposal();
    try {
      await _windowChannel
          .invokeMethod<void>('quit')
          .timeout(const Duration(milliseconds: 700));
    } catch (error) {
      _log('quit channel failed: $error');
    }

    exit(0);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _detachListeners();
    unawaited(_finishDisposal());
  }
}
