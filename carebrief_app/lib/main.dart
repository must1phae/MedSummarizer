import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

void main() {
  runApp(const CareBriefApp());
}

class CareBriefApp extends StatelessWidget {
  const CareBriefApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF5DADE2),
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: 'CareBrief',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: colorScheme,
        scaffoldBackgroundColor: Colors.white,
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<String> _logs = <String>[
    'Jour 1 : Maux de tête légers en fin de matinée.',
    'Jour 2 : Fatigue notable après le déjeuner.',
    'Jour 3 : Douleur abdominale modérée le soir.',
  ];

  final TextEditingController _patientController = TextEditingController(
    text: 'Patient Demo',
  );

  bool _isGenerating = false;

  @override
  void dispose() {
    _patientController.dispose();
    super.dispose();
  }

  String _backendBaseUrl() {
    if (Platform.isAndroid) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  Future<void> _goToAddScreen() async {
    final newLog = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const AddLogScreen()),
    );

    if (newLog != null && newLog.trim().isNotEmpty) {
      setState(() {
        _logs.add(newLog.trim());
      });
    }
  }

  Future<void> _generatePdfReport() async {
    if (_logs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ajoute au moins un symptôme avant de générer.')),
      );
      return;
    }

    final patientName = _patientController.text.trim().isEmpty
        ? 'Patient'
        : _patientController.text.trim();

    setState(() {
      _isGenerating = true;
    });

    try {
      final response = await http
          .post(
            Uri.parse('${_backendBaseUrl()}/api/generate-summary'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(
              {
                'patient_name': patientName,
                'logs': _logs,
              },
            ),
          )
          .timeout(const Duration(seconds: 45));

      if (response.statusCode != 200) {
        String detail = 'Erreur backend (${response.statusCode})';
        try {
          final decoded = jsonDecode(response.body) as Map<String, dynamic>;
          if (decoded['detail'] != null) {
            detail = decoded['detail'].toString();
          }
        } catch (_) {}
        throw Exception(detail);
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final markdown = (decoded['markdown'] as String?)?.trim() ?? '';

      if (markdown.isEmpty) {
        throw Exception('Le backend a retourné un résumé vide.');
      }

      await _openPdf(markdown: markdown, patientName: patientName);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Échec génération: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isGenerating = false;
        });
      }
    }
  }

  Future<void> _openPdf({required String markdown, required String patientName}) async {
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Text(
            'CareBrief - Rapport médical',
            style: pw.TextStyle(
              fontSize: 22,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text('Patient: $patientName', style: const pw.TextStyle(fontSize: 12)),
          pw.SizedBox(height: 4),
          pw.Text('Généré le: ${DateTime.now().toLocal()}', style: const pw.TextStyle(fontSize: 10)),
          pw.Divider(),
          pw.SizedBox(height: 8),
          ..._markdownToPdfWidgets(markdown),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (format) async => doc.save(),
      name: 'carebrief_report.pdf',
    );
  }

  List<pw.Widget> _markdownToPdfWidgets(String markdown) {
    final lines = markdown.split('\n');
    final widgets = <pw.Widget>[];

    for (final raw in lines) {
      final line = raw.trimRight();

      if (line.isEmpty) {
        widgets.add(pw.SizedBox(height: 6));
        continue;
      }

      if (line.startsWith('## ')) {
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 8, bottom: 4),
            child: pw.Text(
              line.substring(3),
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
          ),
        );
        continue;
      }

      if (line.startsWith('# ')) {
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 10, bottom: 6),
            child: pw.Text(
              line.substring(2),
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
          ),
        );
        continue;
      }

      if (line.startsWith('- ')) {
        widgets.add(
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('• '),
              pw.Expanded(child: pw.Text(line.substring(2))),
            ],
          ),
        );
        continue;
      }

      widgets.add(pw.Text(line, style: const pw.TextStyle(fontSize: 12)));
    }

    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('CareBrief'),
        centerTitle: true,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _goToAddScreen,
        icon: const Icon(Icons.add),
        label: const Text('Ajouter un log'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _patientController,
                decoration: const InputDecoration(
                  labelText: 'Nom du patient',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Symptômes enregistrés',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _logs.isEmpty
                    ? const Center(child: Text('Aucun log pour le moment.'))
                    : ListView.separated(
                        itemCount: _logs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF4FAFF),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFD8ECFB)),
                            ),
                            child: Text(_logs[index]),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: _isGenerating ? null : _generatePdfReport,
                  icon: _isGenerating
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.picture_as_pdf),
                  label: Text(
                    _isGenerating ? 'Génération en cours...' : 'Générer le rapport PDF',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AddLogScreen extends StatefulWidget {
  const AddLogScreen({super.key});

  @override
  State<AddLogScreen> createState() => _AddLogScreenState();
}

class _AddLogScreenState extends State<AddLogScreen> {
  final TextEditingController _controller = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();

  bool _isListening = false;
  bool _speechAvailable = false;

  @override
  void dispose() {
    _controller.dispose();
    _speech.stop();
    super.dispose();
  }

  Future<void> _toggleMicrophone() async {
    if (_isListening) {
      await _speech.stop();
      if (!mounted) {
        return;
      }
      setState(() {
        _isListening = false;
      });
      return;
    }

    _speechAvailable = await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          if (mounted) {
            setState(() {
              _isListening = false;
            });
          }
        }
      },
      onError: (_) {
        if (mounted) {
          setState(() {
            _isListening = false;
          });
        }
      },
    );

    if (!_speechAvailable) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Microphone indisponible sur cet appareil.')),
      );
      return;
    }

    await _speech.listen(
      localeId: 'fr_FR',
      partialResults: true,
      onResult: (result) {
        setState(() {
          _controller.text = result.recognizedWords;
          _controller.selection = TextSelection.fromPosition(
            TextPosition(offset: _controller.text.length),
          );
        });
      },
    );

    if (!mounted) {
      return;
    }
    setState(() {
      _isListening = true;
    });
  }

  void _save() {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajouter un symptôme')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _controller,
                minLines: 6,
                maxLines: 10,
                decoration: const InputDecoration(
                  hintText: 'Décris tes symptômes du jour...',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _toggleMicrophone,
                icon: Icon(_isListening ? Icons.mic_off : Icons.mic),
                label: Text(_isListening ? 'Arrêter le micro' : 'Microphone'),
              ),
              const Spacer(),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _save,
                  child: const Text('Sauvegarder'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
