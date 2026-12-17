import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'database.dart';
import 'queue.dart' hide Row;
import 'queue.dart' as data show Row;

const ink = Color(0xff152f30),
    teal = Color(0xff006f62),
    mist = Color(0xfff3f6f4);
const outcomes = ['Order placed', 'Follow up', 'No order', 'Shop closed'];
const gap = SizedBox(height: 16);
void main() => runApp(Fieldbook(db: VisitDatabase()));

class Fieldbook extends StatelessWidget {
  const Fieldbook({super.key, required this.db});
  final VisitDatabase db;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Fieldbook',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: teal,
        primary: teal,
        onSurface: ink,
      ),
      scaffoldBackgroundColor: mist,
      appBarTheme: const AppBarTheme(
        backgroundColor: mist,
        surfaceTintColor: mist,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    ),
    home: Today(db: db),
  );
}

class Today extends StatefulWidget {
  const Today({super.key, required this.db});
  final VisitDatabase db;
  @override
  State<Today> createState() => _TodayState();
}

class _TodayState extends State<Today> {
  late final queue = SyncQueue(widget.db, widget.db.upload, load);
  late final AppLifecycleListener lifecycle;
  late final Timer clock;
  DateTime day = DateTime.now();
  List<data.Row>? visits;
  int generation = 0;
  bool error = false;

  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(
      onResume: () {
        load();
        queue.run();
      },
    );
    clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!DateUtils.isSameDay(day, DateTime.now())) load();
    });
    load();
    queue.run();
  }

  Future<void> load() async {
    final token = ++generation;
    try {
      final rows = await widget.db.today();
      if (mounted && token == generation) {
        setState(() {
          visits = rows;
          day = DateTime.now();
          error = false;
        });
      }
    } catch (_) {
      if (mounted && token == generation) setState(() => error = true);
    }
  }

  @override
  void dispose() {
    queue.dispose();
    lifecycle.dispose();
    clock.cancel();
    super.dispose();
  }

  Future<void> add() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => Entry(widget.db)),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Visit saved on this phone'),
          duration: Duration(seconds: 2),
        ),
      );
      load();
      queue.run();
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = visits ?? [];
    final waiting = rows.where((r) => r['synced'] == 0).length;
    final demo = widget.db.simulateFailure;
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.layers_rounded, color: teal),
            SizedBox(width: 8),
            Text('Fieldbook', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Retry sync',
            onPressed: () async {
              await queue.run();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      queue.failed
                          ? 'Still pending. Will retry automatically.'
                          : 'Sync check complete',
                    ),
                  ),
                );
              }
            },
            icon: const Icon(Icons.sync),
          ),
          PopupMenuButton<bool>(
            onSelected: (v) {
              setState(() => widget.db.simulateFailure = v);
              queue.run();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: !demo,
                child: Text(demo ? 'Restore sync' : 'Simulate sync failure'),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: FilledButton.icon(
            onPressed: add,
            icon: const Icon(Icons.add),
            label: const Text('Log visit'),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: queue.run,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
          itemCount: 1 + (error ? 0 : rows.length),
          itemBuilder: (context, i) {
            if (i > 0) return VisitCard(rows[i - 1]);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: ink,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        MaterialLocalizations.of(context).formatFullDate(day),
                        style: const TextStyle(
                          color: Color(0xffa8e7cd),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        "Today’s visits",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 29,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      gap,
                      if (visits != null && !error)
                        Wrap(
                          spacing: 16,
                          runSpacing: 8,
                          children: [
                            for (final label in [
                              '${rows.length} total',
                              '${rows.length - waiting} synced',
                              '$waiting pending',
                            ])
                              Text(
                                label,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
                gap,
                if (demo || queue.failed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(
                      demo
                          ? 'Demo outage · Restore sync from the menu'
                          : 'Sync delayed · Saved locally, retrying automatically',
                      style: const TextStyle(color: Color(0xff925400)),
                    ),
                  ),
                if (error)
                  TextButton(
                    onPressed: load,
                    child: const Text('Could not read visits. Try again'),
                  )
                else if (visits == null)
                  const Center(child: CircularProgressIndicator())
                else if (rows.isEmpty)
                  const Column(
                    children: [
                      SizedBox(height: 58),
                      CircleAvatar(
                        radius: 38,
                        backgroundColor: Color(0xffd7eee6),
                        child: Icon(
                          Icons.storefront_outlined,
                          size: 38,
                          color: teal,
                        ),
                      ),
                      gap,
                      Text(
                        'No visits yet',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text('Log your first stop, even when offline.'),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class VisitCard extends StatelessWidget {
  const VisitCard(this.visit, {super.key});
  final data.Row visit;
  @override
  Widget build(BuildContext context) {
    final synced = visit['synced'] == 1;
    final photo = visit['photo'] as Uint8List?;
    final time = TimeOfDay.fromDateTime(
      DateTime.fromMillisecondsSinceEpoch(visit['created'] as int),
    );
    final color = synced ? teal : const Color(0xff915300);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xffdfe7e3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox.square(
                  dimension: 50,
                  child: photo == null
                      ? const ColoredBox(
                          color: mist,
                          child: Icon(Icons.storefront_outlined, color: teal),
                        )
                      : Image.memory(photo, fit: BoxFit.cover, cacheWidth: 180),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      visit['shop'] as String,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      visit['outcome'] as String,
                      style: const TextStyle(
                        color: teal,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (visit['note'] != '')
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(visit['note'] as String),
            ),
          const Divider(height: 26, color: mist),
          Row(
            children: [
              Text(time.format(context)),
              const Spacer(),
              Icon(
                synced ? Icons.cloud_done_outlined : Icons.schedule,
                size: 17,
                color: color,
              ),
              const SizedBox(width: 5),
              Text(
                synced ? 'Synced' : 'Pending',
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class Entry extends StatefulWidget {
  const Entry(this.db, {super.key});
  final VisitDatabase db;
  @override
  State<Entry> createState() => _EntryState();
}

class _EntryState extends State<Entry> {
  final shop = TextEditingController(), note = TextEditingController();
  final form = GlobalKey<FormState>();
  String? outcome;
  Uint8List? photo;
  bool busy = false;
  @override
  void dispose() {
    shop.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> capture() async {
    setState(() => busy = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 1000,
        maxHeight: 1000,
        imageQuality: 70,
      );
      if (file != null) {
        final bytes = await file.readAsBytes();
        if (bytes.length > 1500000) throw StateError('Photo too large');
        photo = bytes;
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not attach photo. Check camera access or retake.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      await widget.db.save(shop.text.trim(), outcome!, note.text.trim(), photo);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() => busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Visit not saved. Check storage and try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(
        title: const Text(
          'Log visit',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: IgnorePointer(
          ignoring: busy,
          child: Form(
            key: form,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Shop name',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: shop,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    hintText: 'Enter shop name',
                  ),
                  validator: (v) =>
                      v!.trim().isEmpty ? 'Enter the shop name' : null,
                ),
                gap,
                const Text(
                  'Outcome',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  hint: const Text('Select outcome'),
                  items: [
                    for (final o in outcomes)
                      DropdownMenuItem(value: o, child: Text(o)),
                  ],
                  onChanged: (v) => outcome = v,
                  validator: (v) => v == null ? 'Select an outcome' : null,
                ),
                gap,
                const Text(
                  'Note (optional)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: note,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'What happened at this stop?',
                  ),
                ),
                gap,
                if (photo != null)
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.memory(
                          photo!,
                          height: 160,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        right: 6,
                        top: 6,
                        child: IconButton.filled(
                          tooltip: 'Remove photo',
                          onPressed: () => setState(() => photo = null),
                          icon: const Icon(Icons.close),
                        ),
                      ),
                    ],
                  )
                else
                  OutlinedButton.icon(
                    onPressed: capture,
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: const Text('Add shop front photo'),
                  ),
                const SizedBox(height: 32),
                FilledButton(
                  onPressed: busy ? null : save,
                  child: const Text('Save visit'),
                ),
                gap,
                const Text(
                  'Saved on this phone first. Sync retries automatically.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
