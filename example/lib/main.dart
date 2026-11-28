import 'dart:async';

import 'package:flutter/material.dart';
import 'package:getxm_rx/getxm_rx.dart';

void main() => runApp(const GetxmRxExampleApp());

class GetxmRxExampleApp extends StatefulWidget {
  const GetxmRxExampleApp({super.key});

  @override
  State<GetxmRxExampleApp> createState() => _GetxmRxExampleAppState();
}

class _GetxmRxExampleAppState extends State<GetxmRxExampleApp> {
  final darkMode = false.obs;
  late final StreamSubscription<bool> _darkModeSub;

  @override
  void initState() {
    super.initState();
    _darkModeSub = darkMode.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _darkModeSub.cancel();
    darkMode.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'getxm_rx demo',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
      ),
      themeMode: darkMode.value ? ThemeMode.dark : ThemeMode.light,
      home: DemoPage(darkMode: darkMode),
    );
  }
}

class RxScope extends StatefulWidget {
  const RxScope({super.key, required this.source, required this.builder});

  final RxInterface source;
  final WidgetBuilder builder;

  @override
  State<RxScope> createState() => _RxScopeState();
}

class _RxScopeState extends State<RxScope> {
  late final StreamSubscription _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = widget.source.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

class DemoPage extends StatefulWidget {
  const DemoPage({super.key, required this.darkMode});

  final RxBool darkMode;

  @override
  State<DemoPage> createState() => _DemoPageState();
}

class _DemoPageState extends State<DemoPage> {
  final counter = 0.obs;
  final todos = RxList<String>(<String>['Read the getxm_rx README']);
  final query = ''.obs;
  final matches = RxList<String>();
  final events = RxList<String>();

  final _todoInput = TextEditingController();

  late final Worker _everWorker;
  late final Worker _onceWorker;
  late final Worker _debounceWorker;

  static const _catalog = <String>[
    'Dart',
    'Flutter',
    'RxList',
    'RxMap',
    'RxSet',
    'GetStream',
    'ever',
    'once',
    'debounce',
    'interval',
    'observable',
  ];

  @override
  void initState() {
    super.initState();
    _everWorker = ever(counter, (value) {
      _track('ever: counter is now $value');
    });
    _onceWorker = once(counter, (value) {
      _track('once: first change was $value, worker disposed itself');
    });
    _debounceWorker = debounce(
      query,
      _runSearch,
      time: const Duration(milliseconds: 300),
    );
  }

  @override
  void dispose() {
    _everWorker.dispose();
    _onceWorker.dispose();
    _debounceWorker.dispose();
    _todoInput.dispose();
    counter.close();
    query.close();
    todos.close();
    matches.close();
    events.close();
    super.dispose();
  }

  void _track(String message) {
    events.insert(0, message);
    if (events.length > 6) events.removeLast();
  }

  void _runSearch(String value) {
    final needle = value.trim().toLowerCase();
    matches.assignAll(
      needle.isEmpty
          ? const <String>[]
          : _catalog.where((item) => item.toLowerCase().contains(needle)),
    );
    _track('debounce: "$value" matched ${matches.length} item(s)');
  }

  void _addTodo() {
    final text = _todoInput.text.trim();
    if (text.isEmpty) return;
    todos.add(text);
    _todoInput.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('getxm_rx demo'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          Icon(Icons.dark_mode_outlined),
          Switch(
            value: widget.darkMode.value,
            onChanged: (value) => widget.darkMode.value = value,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _counterCard(context),
          _todosCard(context),
          _searchCard(context),
          _eventsCard(context),
        ],
      ),
    );
  }

  Widget _counterCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Counter: RxInt + ever / once workers',
                style: Theme.of(context).textTheme.titleSmall),
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.remove),
                  onPressed: () => counter.value = counter.value - 1,
                ),
                RxScope(
                  source: counter,
                  builder: (context) => Text(
                    '${counter.value}',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: () => counter.value = counter.value + 1,
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => counter.value = 0,
                  child: const Text('reset'),
                ),
                TextButton(
                  onPressed: counter.refresh,
                  child: const Text('refresh()'),
                ),
              ],
            ),
            Text(
              'reset and refresh only notify when the value actually changes; '
              'refresh() forces one notification.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _todosCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Todos: RxList, one notification per mutation',
                style: Theme.of(context).textTheme.titleSmall),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _todoInput,
                    decoration: const InputDecoration(
                      labelText: 'New todo',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _addTodo(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  icon: const Icon(Icons.playlist_add),
                  onPressed: _addTodo,
                ),
              ],
            ),
            RxScope(
              source: todos,
              builder: (context) => Column(
                children: [
                  for (var i = 0; i < todos.length; i++)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(todos[i]),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => todos.removeAt(i),
                      ),
                    ),
                  if (todos.isEmpty)
                    Text('Nothing left to do.',
                        style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _searchCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Search: debounce worker (300 ms)',
                style: Theme.of(context).textTheme.titleSmall),
            TextField(
              decoration: const InputDecoration(
                labelText: 'Search the catalog',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (value) => query.value = value,
            ),
            const SizedBox(height: 8),
            RxScope(
              source: matches,
              builder: (context) => matches.isEmpty
                  ? Text('Type to search; matches appear once you stop typing.',
                      style: Theme.of(context).textTheme.bodySmall)
                  : Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final match in matches) Chip(label: Text(match)),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _eventsCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Worker log', style: Theme.of(context).textTheme.titleSmall),
            RxScope(
              source: events,
              builder: (context) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (events.isEmpty)
                    Text('Change something above to see events.',
                        style: Theme.of(context).textTheme.bodySmall),
                  for (final event in events)
                    Text(event, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
