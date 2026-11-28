import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'models.dart';
import 'planner.dart';

void main() {
  runApp(const GearLogApp());
}

class GearLogApp extends StatefulWidget {
  const GearLogApp({super.key});

  @override
  State<GearLogApp> createState() => _GearLogAppState();
}

class _GearLogAppState extends State<GearLogApp> {
  final GearLogState state = GearLogState();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        return MaterialApp(
          title: 'GearLog',
          debugShowCheckedModeBanner: false,
          themeMode: state.darkMode ? ThemeMode.dark : ThemeMode.light,
          theme: ThemeData(
            useMaterial3: true,
            colorSchemeSeed: const Color(0xFF173A66),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorSchemeSeed: const Color(0xFF173A66),
          ),
          home: state.signedIn ? MainShell(state: state) : SignInScreen(state: state),
        );
      },
    );
  }
}

class SignInScreen extends StatelessWidget {
  const SignInScreen({super.key, required this.state});
  final GearLogState state;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.directions_car_filled,
                      size: 72, color: Color(0xFF173A66)),
                  const SizedBox(height: 16),
                  const Text(
                    'Welcome to GearLog',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Your vehicle history, maintenance plan and service passport.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  FilledButton(
                    onPressed: state.signIn,
                    child: const Text('Continue with email'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: state.signIn,
                    icon: const Icon(Icons.account_circle),
                    label: const Text('Continue with Google'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.state});
  final GearLogState state;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(state: widget.state),
      TimelinePage(state: widget.state),
      ScanPage(state: widget.state),
      AssistantPage(state: widget.state),
      MorePage(state: widget.state),
    ];
    return Scaffold(
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.timeline_outlined), selectedIcon: Icon(Icons.timeline), label: 'Timeline'),
          NavigationDestination(icon: Icon(Icons.document_scanner_outlined), selectedIcon: Icon(Icons.document_scanner), label: 'Scan'),
          NavigationDestination(icon: Icon(Icons.smart_toy_outlined), selectedIcon: Icon(Icons.smart_toy), label: 'Assistant'),
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view), label: 'More'),
        ],
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.state});
  final GearLogState state;

  @override
  Widget build(BuildContext context) {
    final vehicle = state.selectedVehicle;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('GearLog', style: TextStyle(fontSize: 15)),
            Text(vehicle.nickname, style: const TextStyle(fontSize: 13)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Switch vehicle',
            onPressed: () => showVehiclePicker(context, state),
            icon: const Icon(Icons.swap_horiz),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(child: Text('Vehicle health', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
                      Chip(
                        avatar: const Icon(Icons.check_circle, color: Colors.green),
                        label: const Text('OK'),
                        side: BorderSide(color: Colors.green.shade200),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('${vehicle.make} ${vehicle.model} ${vehicle.year}',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  Text('${vehicle.registration}  •  ${vehicle.odometerKm} km'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text('Due next', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          ...state.alerts.map((alert) => Card(
                child: ListTile(
                  leading: const Icon(Icons.build_circle, color: Colors.amber),
                  title: Text(alert),
                  subtitle: const Text('Estimate'),
                  trailing: const Icon(Icons.chevron_right),
                ),
              )),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => showRecordDialog(context, state),
            icon: const Icon(Icons.add),
            label: const Text('Add service record'),
          ),
        ],
      ),
    );
  }
}

class TimelinePage extends StatelessWidget {
  const TimelinePage({super.key, required this.state});
  final GearLogState state;

  @override
  Widget build(BuildContext context) {
    final records = state.records;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Service timeline'),
        actions: [
          IconButton(
            tooltip: 'Add record',
            onPressed: () => showRecordDialog(context, state),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: records.isEmpty
          ? const Center(child: Text('No records yet'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: records.length,
              itemBuilder: (context, index) {
                final record = records[index];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Icon(record.type == 'fuel'
                          ? Icons.local_gas_station
                          : Icons.build),
                    ),
                    title: Text(record.description),
                    subtitle: Text(
                        '${record.workshop} • ${record.odometerKm} km'),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('LKR ${record.cost.toStringAsFixed(0)}'),
                        Text('${record.date.day}/${record.date.month}/${record.date.year}',
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class ScanPage extends StatefulWidget {
  const ScanPage({super.key, required this.state});
  final GearLogState state;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  bool extracted = false;
  bool saving = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Receipt scanner')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Card(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(extracted ? Icons.verified : Icons.document_scanner,
                        size: 72,
                        color: Theme.of(context).colorScheme.primary),
                    const SizedBox(height: 16),
                    Text(extracted
                        ? 'Draft ready for verification'
                        : 'Capture or choose a receipt'),
                    if (extracted)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Date: 28/11/2026\nOdometer: 45,240 km\nWorkshop: Central Auto\nTotal: LKR 9,500',
                          textAlign: TextAlign.left,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (!extracted)
              FilledButton.icon(
                onPressed: () => setState(() => extracted = true),
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Scan with AI'),
              )
            else
              FilledButton.icon(
                onPressed: saving
                    ? null
                    : () async {
                        setState(() => saving = true);
                        await Future<void>.delayed(
                            const Duration(milliseconds: 500));
                        if (!context.mounted) {
                          return;
                        }
                        widget.state.addRecord(ServiceRecord(
                          id: DateTime.now().millisecondsSinceEpoch.toString(),
                          type: 'service',
                          date: DateTime(2026, 11, 28),
                          odometerKm: 45240,
                          cost: 9500,
                          workshop: 'Central Auto',
                          description: 'Scanned service invoice',
                          verified: true,
                        ));
                        setState(() {
                          extracted = false;
                          saving = false;
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Verified record saved')),
                        );
                      },
                icon: const Icon(Icons.save),
                label: Text(saving ? 'Saving...' : 'Confirm and save'),
              ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => showRecordDialog(context, widget.state),
              child: const Text('Enter manually instead'),
            ),
          ],
        ),
      ),
    );
  }
}

class AssistantPage extends StatefulWidget {
  const AssistantPage({super.key, required this.state});
  final GearLogState state;

  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  final TextEditingController controller = TextEditingController();
  final List<ChatMessage> messages = [
    ChatMessage(
      text:
          'Hello. I can explain maintenance findings and warning symptoms from your vehicle history. For safety-critical issues, see a qualified mechanic.',
      isUser: false,
    ),
  ];

  void send() {
    final question = controller.text.trim();
    if (question.isEmpty) {
      return;
    }
    setState(() {
      messages.add(ChatMessage(text: question, isUser: true));
      controller.clear();
      messages.add(ChatMessage(
        text:
            'Based on the owner history: your engine oil is estimated to be due in about 89 days or 2,225 km. This is a rule-based estimate; confirm the exact interval in the Toyota Corolla manual. Urgency: SOON. [R1] [M1]',
        isUser: false,
      ));
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('GearLog Assistant')),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: const Text(
              'Decision support only — not a substitute for a mechanic or manufacturer manual.',
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: messages.length,
              itemBuilder: (context, index) {
                final message = messages[index];
                return Align(
                  alignment: message.isUser
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Card(
                      color: message.isUser
                          ? Theme.of(context).colorScheme.primaryContainer
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(message.text),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    onSubmitted: (_) => send(),
                    decoration: const InputDecoration(
                      hintText: 'Ask about a maintenance question',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: send,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ChatMessage {
  ChatMessage({required this.text, required this.isUser});
  final String text;
  final bool isUser;
}

class MorePage extends StatelessWidget {
  const MorePage({super.key, required this.state});
  final GearLogState state;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _moreTile(context, Icons.directions_car, 'Vehicles', 'Manage profiles',
              () => showVehicles(context, state)),
          _moreTile(context, Icons.speed, 'Maintenance planner', 'Due dates and wear',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => PlannerPage(state: state)))),
          _moreTile(context, Icons.analytics_outlined, 'Analytics', 'Spending and TCO',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => AnalyticsPage(state: state)))),
          _moreTile(context, Icons.folder_open, 'Document vault', 'Insurance and licences',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => DocumentsPage(state: state)))),
          _moreTile(context, Icons.qr_code_2, 'Digital Service Passport', 'Create and revoke shares',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => PassportPage(state: state)))),
          _moreTile(context, Icons.settings, 'Settings', 'Units, theme and account',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => SettingsPage(state: state)))),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Sign out'),
            onTap: state.signOut,
          ),
        ],
      ),
    );
  }

  Widget _moreTile(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class PlannerPage extends StatelessWidget {
  const PlannerPage({super.key, required this.state});
  final GearLogState state;

  @override
  Widget build(BuildContext context) {
    final now = DateTime(2026, 11, 28);
    final oil = computeSchedule(
      label: 'Engine oil',
      intervalKm: 10000,
      intervalMonths: 12,
      lastKm: 40000,
      lastDate: DateTime(2026, 1, 1),
      nowKm: state.selectedVehicle.odometerKm.toDouble(),
      now: now,
      kmPerDay: 25,
      severity: 0.7225,
    );
    final tyres = computeSchedule(
      label: 'Tyres',
      intervalKm: 40000,
      intervalMonths: 36,
      lastKm: 30000,
      lastDate: DateTime(2025, 11, 28),
      nowKm: state.selectedVehicle.odometerKm.toDouble(),
      now: now,
      kmPerDay: 25,
      severity: 0.7225,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Maintenance planner')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _scheduleCard(context, oil),
          _scheduleCard(context, tyres),
        ],
      ),
    );
  }

  Widget _scheduleCard(BuildContext context, ScheduleResult schedule) {
    final percentage = (schedule.wear.clamp(0, 1)).toDouble();
    final due =
        '${schedule.nextDue.day}/${schedule.nextDue.month}/${schedule.nextDue.year}';
    final colour = schedule.status == 'overdue'
        ? Colors.red
        : schedule.status == 'soon'
            ? Colors.amber
            : Colors.green;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(schedule.label,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                Chip(
                  avatar: Icon(Icons.circle, size: 12, color: colour),
                  label: Text(schedule.status.toUpperCase()),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: percentage,
              minHeight: 8,
              color: colour,
              backgroundColor: colour.withValues(alpha: 0.15),
            ),
            const SizedBox(height: 12),
            Text('Estimated due: $due'),
            Text('Distance threshold: ${schedule.nextDueKm} km'),
            const SizedBox(height: 8),
            Text(schedule.explanation),
          ],
        ),
      ),
    );
  }
}

class AnalyticsPage extends StatelessWidget {
  const AnalyticsPage({super.key, required this.state});
  final GearLogState state;

  @override
  Widget build(BuildContext context) {
    final total = state.records.fold<double>(
        0, (sum, record) => sum + record.cost);
    final costPerKm =
        state.selectedVehicle.odometerKm == 0 ? 0 : total / state.selectedVehicle.odometerKm;
    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _metricCard(context, 'Total recorded spend', 'LKR ${total.toStringAsFixed(0)}'),
          _metricCard(context, 'Cost per km', 'LKR ${costPerKm.toStringAsFixed(2)}'),
          _metricCard(context, 'Next 12 months', 'Estimated LKR 72,000'),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Spend by month',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 180,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final value in [40, 28, 65, 35, 85, 55])
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Container(
                                height: value * 1.6,
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricCard(BuildContext context, String title, String value) {
    return Card(
      child: ListTile(
        title: Text(title),
        trailing: Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class DocumentsPage extends StatelessWidget {
  const DocumentsPage({super.key, required this.state});
  final GearLogState state;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Document vault'),
        actions: [
          IconButton(
            tooltip: 'Add document',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Document upload ready')),
              );
            },
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          Card(
            child: ListTile(
              leading: Icon(Icons.shield),
              title: Text('Vehicle insurance'),
              subtitle: Text('Expires 14 Dec 2026'),
              trailing: Chip(label: Text('14 days')),
            ),
          ),
          Card(
            child: ListTile(
              leading: Icon(Icons.badge),
              title: Text('Driving licence'),
              subtitle: Text('Expires 09 Apr 2027'),
              trailing: Icon(Icons.chevron_right),
            ),
          ),
          Card(
            child: ListTile(
              leading: Icon(Icons.receipt_long),
              title: Text('Revenue licence'),
              subtitle: Text('Expires 31 Jan 2027'),
              trailing: Icon(Icons.chevron_right),
            ),
          ),
        ],
      ),
    );
  }
}

class PassportPage extends StatefulWidget {
  const PassportPage({super.key, required this.state});
  final GearLogState state;

  @override
  State<PassportPage> createState() => _PassportPageState();
}

class _PassportPageState extends State<PassportPage> {
  bool includeCosts = false;
  bool includeWorkshops = true;
  bool active = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Digital Service Passport')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.state.selectedVehicle.nickname,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w700)),
                  Text(widget.state.selectedVehicle.registration),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Include workshop names'),
                    value: includeWorkshops,
                    onChanged: (value) =>
                        setState(() => includeWorkshops = value),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Include costs'),
                    value: includeCosts,
                    onChanged: (value) => setState(() => includeCosts = value),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (!active)
            FilledButton.icon(
              onPressed: () => setState(() => active = true),
              icon: const Icon(Icons.qr_code),
              label: const Text('Create 7-day passport'),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Icon(Icons.qr_code_2, size: 160),
                    const Text('gearlog.app/p/demo-token',
                        style: TextStyle(fontFamily: 'monospace')),
                    const SizedBox(height: 8),
                    const Text('Read-only • expires in 7 days'),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => setState(() => active = false),
                      child: const Text('Revoke passport'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.state});
  final GearLogState state;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            title: const Text('Use kilometres'),
            subtitle: Text(state.kmUnit ? 'Kilometres enabled' : 'Miles enabled'),
            value: state.kmUnit,
            onChanged: (_) => state.toggleUnit(),
          ),
          SwitchListTile(
            title: const Text('Dark theme'),
            value: state.darkMode,
            onChanged: (_) => state.toggleTheme(),
          ),
          const Divider(),
          const ListTile(
            leading: Icon(Icons.notifications),
            title: Text('Notifications'),
            subtitle: Text('Service and document expiry reminders'),
          ),
          const ListTile(
            leading: Icon(Icons.download),
            title: Text('Export my data'),
          ),
          const ListTile(
            leading: Icon(Icons.delete_forever),
            title: Text('Delete account'),
          ),
        ],
      ),
    );
  }
}

Future<void> showVehiclePicker(BuildContext context, GearLogState state) async {
  await showModalBottomSheet<void>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final vehicle in state.vehicles)
            ListTile(
              leading: const Icon(Icons.directions_car),
              title: Text(vehicle.nickname),
              subtitle: Text(vehicle.registration),
              selected: vehicle.id == state.selectedVehicleId,
              onTap: () {
                state.selectVehicle(vehicle.id);
                Navigator.pop(context);
              },
            ),
          ListTile(
            leading: const Icon(Icons.add),
            title: const Text('Add vehicle'),
            onTap: () {
              Navigator.pop(context);
              showAddVehicleDialog(context, state);
            },
          ),
        ],
      ),
    ),
  );
}

Future<void> showVehicles(BuildContext context, GearLogState state) async {
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(
          title: const Text('Vehicles'),
          actions: [
            IconButton(
              onPressed: () => showAddVehicleDialog(context, state),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final vehicle in state.vehicles)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.directions_car),
                  title: Text(vehicle.nickname),
                  subtitle: Text(
                      '${vehicle.make} ${vehicle.model} • ${vehicle.registration}'),
                  trailing: Text('${vehicle.odometerKm} km'),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showAddVehicleDialog(
    BuildContext context, GearLogState state) async {
  final nickname = TextEditingController();
  final registration = TextEditingController();
  final make = TextEditingController(text: 'Toyota');
  final model = TextEditingController(text: 'Corolla');
  final odometer = TextEditingController(text: '45000');
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Add vehicle'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nickname,
                decoration: const InputDecoration(labelText: 'Nickname')),
            TextField(
                controller: registration,
                decoration: const InputDecoration(labelText: 'Registration')),
            TextField(
                controller: make,
                decoration: const InputDecoration(labelText: 'Make')),
            TextField(
                controller: model,
                decoration: const InputDecoration(labelText: 'Model')),
            TextField(
                controller: odometer,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Odometer (km)')),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (nickname.text.trim().isEmpty ||
                registration.text.trim().isEmpty) {
              return;
            }
            state.addVehicle(Vehicle(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              nickname: nickname.text.trim(),
              registration: registration.text.trim(),
              make: make.text.trim(),
              model: model.text.trim(),
              year: DateTime.now().year,
              fuelType: 'Petrol',
              odometerKm: int.tryParse(odometer.text) ?? 0,
            ));
            Navigator.pop(dialogContext);
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
  nickname.dispose();
  registration.dispose();
  make.dispose();
  model.dispose();
  odometer.dispose();
}

Future<void> showRecordDialog(
    BuildContext context, GearLogState state) async {
  final description = TextEditingController();
  final workshop = TextEditingController();
  final odometer = TextEditingController(
      text: state.selectedVehicle.odometerKm.toString());
  final cost = TextEditingController();
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Add service record'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: description,
                decoration:
                    const InputDecoration(labelText: 'Service or repair')),
            TextField(
                controller: workshop,
                decoration: const InputDecoration(labelText: 'Workshop')),
            TextField(
                controller: odometer,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Odometer (km)')),
            TextField(
                controller: cost,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Cost (LKR)')),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (description.text.trim().isEmpty) {
              return;
            }
            state.addRecord(ServiceRecord(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              type: 'service',
              date: DateTime.now(),
              odometerKm: int.tryParse(odometer.text) ?? 0,
              cost: double.tryParse(cost.text) ?? 0,
              workshop:
                  workshop.text.trim().isEmpty ? 'Not specified' : workshop.text.trim(),
              description: description.text.trim(),
            ));
            Navigator.pop(dialogContext);
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
  description.dispose();
  workshop.dispose();
  odometer.dispose();
  cost.dispose();
}
