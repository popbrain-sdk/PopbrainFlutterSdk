import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:popbrain_ads_sdk/popbrain_ads_sdk.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Referrer/clickId logging is noisy and reveals attribution data, so it is tied to the
  // debug build exactly as an integrator should tie it. Set before initialize() so the
  // referrer lookup itself is logged.
  PopbrainAdsSdk.setLoggingEnabled(kDebugMode);

  await PopbrainAdsSdk.initialize();

  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Popbrain Ads SDK',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _eventNameController = TextEditingController(text: 'purchase');
  final _log = <String>[];

  @override
  void dispose() {
    _eventNameController.dispose();
    super.dispose();
  }

  void _sendEvent() {
    final name = _eventNameController.text.trim();
    if (name.isEmpty) {
      _append('Event name is empty — the SDK would drop this.');
      return;
    }

    PopbrainAdsSdk.trackEvent(name, {
      'value': 499,
      'currency': 'INR',
      'items': [
        {'sku': 'pro_monthly', 'qty': 1},
      ],
    });

    _append("Sent '$name'.");
  }

  void _append(String line) => setState(() => _log.insert(0, line));

  @override
  Widget build(BuildContext context) {
    final clickId = PopbrainAdsSdk.getClickId();

    return Scaffold(
      appBar: AppBar(title: const Text('Popbrain Ads SDK')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: ListTile(
                title: const Text('clickId'),
                subtitle: Text(clickId ?? 'null — organic install, or not resolved yet'),
                trailing: IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: () => setState(() {}),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'The install is read and reported by initialize() in main(). A locally '
              'installed build has no Play referrer, so clickId stays null here.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const Divider(height: 32),
            TextField(
              controller: _eventNameController,
              decoration: const InputDecoration(
                labelText: 'Event name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _sendEvent,
              icon: const Icon(Icons.send),
              label: const Text('Send event'),
            ),
            const Divider(height: 32),
            Expanded(
              child: _log.isEmpty
                  ? const Center(child: Text('No events sent yet.'))
                  : ListView.builder(
                      itemCount: _log.length,
                      itemBuilder: (context, i) => Text(_log[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
