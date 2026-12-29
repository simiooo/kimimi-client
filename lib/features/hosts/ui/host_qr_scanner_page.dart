import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/app/theme/kimi_icons.dart';

import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../app/theme/kimi_theme.dart';

/// 主机二维码扫码页。
///
/// 相机不可用、权限被拒或桌面/模拟器环境无摄像头时显示友好提示，并允许
/// 用户一键改用手动粘贴 / 输入。
class HostQrScannerPage extends StatefulWidget {
  const HostQrScannerPage({super.key});

  @override
  State<HostQrScannerPage> createState() => _HostQrScannerPageState();
}

class _HostQrScannerPageState extends State<HostQrScannerPage> {
  bool _handled = false;

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue;
      if (value != null && value.trim().isNotEmpty) {
        _handled = true;
        Navigator.of(context).pop(value);
        return;
      }
    }
  }

  void _useManualInput() {
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  String _errorText(Object error) {
    if (error is MobileScannerException) {
      switch (error.errorCode) {
        case MobileScannerErrorCode.permissionDenied:
          return '未获得相机权限，请改用「从粘贴链接导入」或手动输入地址';
        case MobileScannerErrorCode.unsupported:
          return '当前设备不支持摄像头，请改用手动输入';
        default:
          break;
      }
    }
    return '无法启动相机，请改用「从粘贴链接导入」或手动输入地址';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('扫码添加主机'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        shape: const Border(),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: EdgeInsets.all(tokens.space6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(KimiIcons.cameraOff, size: 40, color: Colors.white70),
                    SizedBox(height: tokens.space3),
                    Text(
                      _errorText(error),
                      key: const ValueKey('qr-scanner-error-text'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: tokens.space4,
            right: tokens.space4,
            bottom: tokens.space6,
            child: Column(
              children: [
                const Text(
                  '对准网关终端输出的配对或邀请二维码',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                SizedBox(height: tokens.space4),
                OutlinedButton.icon(
                  key: const ValueKey('qr-scanner-manual-button'),
                  onPressed: _useManualInput,
                  icon: const Icon(KimiIcons.keyboard, size: 18),
                  label: const Text('改用手动粘贴或输入'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
