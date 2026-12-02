import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../services/admin_service.dart';
import '../../utils/device_file_saver.dart';
import '../../utils/owner_report_pdf_builder.dart';

class OwnerReportViewerScreen extends StatefulWidget {
  final String url;
  final String periode;
  final List<Map<String, dynamic>>? pembayaranList;

  const OwnerReportViewerScreen({
    super.key,
    required this.url,
    required this.periode,
    this.pembayaranList,
  });

  @override
  State<OwnerReportViewerScreen> createState() =>
      _OwnerReportViewerScreenState();
}

class _OwnerReportViewerScreenState extends State<OwnerReportViewerScreen> {
  late final WebViewController _controller;
  final AdminService _adminService = AdminService();
  bool _isLoading = true;
  bool _isSavingPdf = false;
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
          } else if (msg.message == 'downloadPdf' || msg.message == 'printPdf') {
            _downloadAndSavePdf();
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
            // Intercept Kembali dan window.print() (yang tidak bekerja di WebView Android)
            _controller.runJavaScript('''
              (function() {
                function sendMsg(m) {
                  try {
                    if (window.FlutterChannel && window.FlutterChannel.postMessage) {
                      window.FlutterChannel.postMessage(m);
                      return true;
                    }
                  } catch(e) {}
                  return false;
                }
                window.print = function() {
                  sendMsg('downloadPdf');
                };
                window.handleKembali = function(e) {
                  if (e && e.preventDefault) e.preventDefault();
                  if (!sendMsg('goBack')) {
                    try { window.location.href = 'app://back'; } catch(ex) {}
                  }
                  return false;
                };
                var elements = document.querySelectorAll('button, a');
                elements.forEach(function(el) {
                  var txt = (el.textContent || el.innerText || '').trim();
                  if (txt.indexOf('Kembali') !== -1 || txt.indexOf('back') !== -1) {
                    el.onclick = function(e) {
                      if (e && e.preventDefault) e.preventDefault();
                      if (e && e.stopPropagation) e.stopPropagation();
                      if (!sendMsg('goBack')) {
                        try { window.location.href = 'app://back'; } catch(ex) {}
                      }
                      return false;
                    };
                  } else if (txt.indexOf('Cetak') !== -1 || txt.indexOf('PDF') !== -1) {
                    el.onclick = function(e) {
                      if (e && e.preventDefault) e.preventDefault();
                      if (e && e.stopPropagation) e.stopPropagation();
                      sendMsg('downloadPdf');
                      return false;
                    };
                  }
                });
              })();
            ''');
          },
          onWebResourceError: (error) {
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

  Future<List<Map<String, dynamic>>> _resolvePayments() async {
    if (widget.pembayaranList != null && widget.pembayaranList!.isNotEmpty) {
      return widget.pembayaranList!;
    }
    return _adminService.getPembayaran();
  }

  String _safePdfFilename() {
    final cleanPeriode = widget.periode.trim().isEmpty ||
            widget.periode.trim().toLowerCase() == 'semua'
        ? 'Semua_Periode'
        : widget.periode.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    return 'Laporan_SPP_${cleanPeriode}_$stamp.pdf';
  }

  Future<void> _downloadAndSavePdf() async {
    if (_isSavingPdf) return;
    setState(() => _isSavingPdf = true);

    try {
      final payments = await _resolvePayments();
      final pdfBytes = await OwnerReportPdfBuilder.build(
        periode: widget.periode,
        allPembayaran: payments,
      );
      final filename = _safePdfFilename();
      final saved = await DeviceFileSaver.saveToDownloads(
        bytes: pdfBytes,
        filename: filename,
        mimeType: DeviceFileSaver.mimePdf,
      );

      if (!mounted) return;
      setState(() => _isSavingPdf = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('PDF tersimpan di ${saved.displayPath}'),
          backgroundColor: const Color(0xFF059669),
          action: SnackBarAction(
            label: 'Buka',
            textColor: Colors.white,
            onPressed: () {
              DeviceFileSaver.openUri(
                uri: saved.uri,
                mimeType: DeviceFileSaver.mimePdf,
              );
            },
          ),
        ),
      );

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.picture_as_pdf_rounded,
                  color: Color(0xFFEF4444), size: 26),
              SizedBox(width: 10),
              Text('Laporan PDF Tersimpan'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'File laporan PDF telah disimpan ke folder Download perangkat Anda:',
                style: const TextStyle(fontSize: 13, color: Color(0xFF334155)),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  saved.displayPath,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              icon: const Icon(Icons.share_rounded, size: 16),
              label: const Text('Bagikan'),
              onPressed: () async {
                Navigator.pop(ctx);
                await DeviceFileSaver.shareUri(
                  uri: saved.uri,
                  mimeType: DeviceFileSaver.mimePdf,
                  title: 'Bagikan Laporan SPP (${widget.periode})',
                );
              },
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F172A),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Buka PDF'),
              onPressed: () async {
                Navigator.pop(ctx);
                await DeviceFileSaver.openUri(
                  uri: saved.uri,
                  mimeType: DeviceFileSaver.mimePdf,
                );
              },
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSavingPdf = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Gagal menyimpan PDF: ${e.toString().replaceAll('Exception: ', '')}'),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    }
  }

  Future<void> _printWithSystemDialog() async {
    if (_isSavingPdf) return;
    setState(() => _isSavingPdf = true);
    try {
      final payments = await _resolvePayments();
      final pdfBytes = await OwnerReportPdfBuilder.build(
        periode: widget.periode,
        allPembayaran: payments,
      );
      if (!mounted) return;
      setState(() => _isSavingPdf = false);
      await DeviceFileSaver.printPdfBytes(
        bytes: pdfBytes,
        jobName: 'Laporan_SPP_${widget.periode}',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSavingPdf = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Gagal membuka dialog cetak: ${e.toString().replaceAll('Exception: ', '')}'),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    }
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
              tooltip: 'Cetak via Printer / Save as PDF',
              icon: const Icon(Icons.print_rounded, color: Color(0xFFF59E0B)),
              onPressed: _isSavingPdf ? null : _printWithSystemDialog,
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
                        'Unduh ke Download atau Cetak PDF',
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
                      onPressed: _isSavingPdf ? null : _downloadAndSavePdf,
                      icon: _isSavingPdf
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF0F172A),
                              ),
                            )
                          : const Icon(Icons.download_rounded, size: 16),
                      label: Text(_isSavingPdf ? 'Menyimpan...' : 'Unduh PDF'),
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
