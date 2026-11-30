import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class OwnerReportViewerScreen extends StatefulWidget {
  final String url;
  final String periode;

  const OwnerReportViewerScreen({
    super.key,
    required this.url,
    required this.periode,
  });

  @override
  State<OwnerReportViewerScreen> createState() => _OwnerReportViewerScreenState();
}

class _OwnerReportViewerScreenState extends State<OwnerReportViewerScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;
  int _progress = 0;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..addJavaScriptChannel(
        'FlutterChannel',
        onMessageReceived: (JavaScriptMessage msg) {
          if (msg.message == 'goBack' || msg.message == 'kembali') {
            if (mounted) Navigator.of(context).pop();
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (mounted) {
              setState(() {
                _progress = progress;
                _isLoading = progress < 100;
              });
            }
          },
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
            // Injeksi otomatis agar elemen atau tombol Kembali pada dokumen HTML selalu memanggil FlutterChannel
            _controller.runJavaScript('''
              (function() {
                function triggerBack() {
                  try {
                    if (window.FlutterChannel && window.FlutterChannel.postMessage) {
                      window.FlutterChannel.postMessage('goBack');
                      return;
                    }
                  } catch(e) {}
                  try {
                    window.location.href = 'app://back';
                  } catch(e) {}
                }
                window.handleKembali = function(e) {
                  if (e && e.preventDefault) e.preventDefault();
                  triggerBack();
                  return false;
                };
                var elements = document.querySelectorAll('button, a');
                elements.forEach(function(el) {
                  var txt = (el.textContent || el.innerText || '').trim();
                  if (txt.indexOf('Kembali') !== -1 || txt.indexOf('back') !== -1) {
                    el.onclick = function(e) {
                      if (e && e.preventDefault) e.preventDefault();
                      if (e && e.stopPropagation) e.stopPropagation();
                      triggerBack();
                      return false;
                    };
                  }
                });
              })();
            ''');
          },
          onWebResourceError: (error) {
            // Tangani custom scheme app://back jika browser melaporkan net::ERR_UNKNOWN_URL_SCHEME
            if (error.url?.startsWith('app://') == true ||
                error.description.contains('ERR_UNKNOWN_URL_SCHEME')) {
              if (mounted) Navigator.of(context).pop();
              return;
            }
            if (mounted) setState(() => _isLoading = false);
          },
          onNavigationRequest: (NavigationRequest request) {
            final url = request.url.toLowerCase();
            if (url.startsWith('app://back') ||
                url.startsWith('app://close') ||
                url.contains('action=back') ||
                url.endsWith('#kembali') ||
                url.endsWith('#back')) {
              if (mounted) Navigator.of(context).pop();
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(
        Uri.parse(widget.url),
        headers: const {
          'ngrok-skip-browser-warning': 'true',
        },
      );
  }

  void _triggerPrint() {
    _controller.runJavaScript('window.print();');
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {},
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0F172A),
          foregroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            tooltip: 'Kembali ke Dashboard',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Laporan Keuangan PDF',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              Text(
                'Periode: ${widget.periode}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Cetak / Simpan PDF',
              icon: const Icon(Icons.print_rounded, color: Color(0xFFF59E0B)),
              onPressed: _triggerPrint,
            ),
            IconButton(
              tooltip: 'Muat Ulang',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () => _controller.reload(),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (_isLoading)
                LinearProgressIndicator(
                  value: _progress / 100,
                  backgroundColor: const Color(0xFF1E293B),
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(Color(0xFFF59E0B)),
                ),
              Expanded(
                child: WebViewWidget(controller: _controller),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: const BoxDecoration(
                  color: Color(0xFF1E293B),
                  border: Border(
                    top: BorderSide(color: Color(0xFF334155)),
                  ),
                ),
                child: Row(
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Color(0xFF475569)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded, size: 16),
                      label: const Text('Kembali'),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Simpan/Cetak laporan keuangan sebagai PDF',
                        style: TextStyle(
                            color: Color(0xFF94A3B8), fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF59E0B),
                        foregroundColor: const Color(0xFF0F172A),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        textStyle: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      onPressed: _triggerPrint,
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                      label: const Text('Cetak PDF'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
