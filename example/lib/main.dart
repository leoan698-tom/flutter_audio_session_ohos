import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: AudioSessionDemoPage()));

class AudioSessionDemoPage extends StatefulWidget {
  const AudioSessionDemoPage({super.key});

  @override
  State<AudioSessionDemoPage> createState() => _AudioSessionDemoPageState();
}

class _AudioSessionDemoPageState extends State<AudioSessionDemoPage> {
  String _log = 'Initializing...';

  @override
  void initState() {
    super.initState();
    _initSession();
  }

  Future<void> _initSession() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    session.becomingNoisyEventStream.listen((_) {
      setState(() => _log = 'Headphones unplugged -> pause playback immediately!');
    });
    session.interruptionEventStream.listen((event) {
      setState(() => _log = 'Interruption: begin=${event.begin}, type=${event.type}');
    });
    final devices = await session.getDevices();
    setState(() => _log = 'Active devices: ${devices.map((d) => d.name).join(', ')}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('OHOS AudioSession Demo')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(_log),
      ),
    );
  }
}
