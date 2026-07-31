import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:popbrain_ads_sdk/popbrain_ads_sdk.dart';

void main() {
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

  String? _clickId;
  bool _resolved = false;

  @override
  void initState() {
    super.initState();
    // Referrer/clickId logging is noisy and reveals attribution data, so it is tied to the
    // debug build exactly as an integrator should tie it.
    PopbrainAdsSdk.setLoggingEnabled(kDebugMode);
    _refreshClickId();
  }

  @override
  void dispose() {
    _eventNameController.dispose();
    super.dispose();
  }

  Future<void> _refreshClickId() async {
    final clickId = await PopbrainAdsSdk.getClickId();
    if (!mounted) return;
    setState(() {
      _clickId = clickId;
      _resolved = true;
    });
  }

  Future<void> _sendEvent() async {
    final name = _eventNameController.text.trim();
    if (name.isEmpty) {
      _append('Event name is empty — the SDK would drop this.');
      return;
    }

    await PopbrainAdsSdk.trackEvent(name, {
      'value': 499,
      'currency': 'INR',
      // Nested containers are serialised as real JSON by the plugin.
      'items': [
        {'sku': 'pro_monthly', 'qty': 1},
      ],
    });

    _append("Sent '$name'.");
  }

  void _append(String line) {
    setState(() => _log.insert(0, line));
  }

  @override
  Widget build(BuildContext context) {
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
                subtitle: Text(_attributionLabel()),
                trailing: IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: _refreshClickId,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'The install is reported automatically at app start — nothing to call. '
              'The referrer is read off the main thread, so an early read can be null; '
              'refresh after a moment.',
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

  String _attributionLabel() {
    if (!_resolved) return 'Reading…';
    final clickId = _clickId;
    if (clickId == null) return 'null — organic install, or not resolved yet';
    return clickId;
  }
}
