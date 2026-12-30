import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

// You might need this line to completely suppress the warning related to StreamBuilder's context usage
// ignore_for_file: use_build_context_synchronously

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // --- START: ADD THESE LINES ---
  if (kDebugMode) {
    // 1. Redirect Firestore to the local emulator (127.0.0.1:8080)
    // The port 8080 is visible in your terminal screenshot.
    FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8080);

    // 2. Redirect Auth to the local emulator (port 9099 is the default for Auth)
    await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9099);
  }
  // --- END: ADD THESE LINES ---

  runApp(const MediMeetApp());
}

class MediMeetApp extends StatelessWidget {
  const MediMeetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MediMeet',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: const Color(0xFF00BFA5),
        scaffoldBackgroundColor: const Color(0xFFE0F2F1),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF00BFA5),
          foregroundColor: Colors.white,
        ),
      ),
      home: const LandingPage(),
    );
  }
}

/// ---------------- Landing Page ----------------
class LandingPage extends StatelessWidget {
  const LandingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFB2DFDB), // Hospital teal
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.network(
                "https://cdn-icons-png.flaticon.com/512/3774/3774299.png",
                height: 120,
              ),
              const SizedBox(height: 20),
              const Text(
                "MediMeet",
                style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF00796B)),
              ),
              const SizedBox(height: 10),
              const Text(
                "Your Health, Our Priority",
                style: TextStyle(fontSize: 16, color: Colors.black54),
              ),
              const SizedBox(height: 40),
              ElevatedButton(
                onPressed: () {
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const LoginPage(isDoctor: false)));
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF80CBC4),
                  minimumSize: const Size(300, 50),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text("Login as Patient"),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const LoginPage(isDoctor: true)));
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF80CBC4),
                  minimumSize: const Size(300, 50),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text("Login as Doctor"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ---------------- Login Page ----------------
class LoginPage extends StatefulWidget {
  final bool isDoctor;
  const LoginPage({super.key, required this.isDoctor});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  bool loading = false;

  Future<void> login() async {
    if (_formKey.currentState!.validate()) {
      setState(() => loading = true);
      try {
        final UserCredential user = await FirebaseAuth.instance
            .signInWithEmailAndPassword(
            email: emailController.text.trim(),
            password: passwordController.text.trim());

        // Check mounted status after the first async gap (signInWithEmailAndPassword)
        if (!mounted) return;

        final snapshot = await FirebaseFirestore.instance
            .collection(widget.isDoctor ? 'doctors' : 'patients')
            .doc(user.user!.uid)
            .get();

        // Check mounted status after the second async gap (firestore get)
        if (!mounted) return;

        if (!snapshot.exists) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Invalid credentials. Please sign up')),
          );
          await FirebaseAuth.instance.signOut();
        } else {
          Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                  builder: (_) => widget.isDoctor
                      ? DoctorDashboard(userId: user.user!.uid)
                      : PatientDashboard(userId: user.user!.uid)));
        }
      } on FirebaseAuthException catch (e) {
        // Check mounted status in the catch block
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message ?? 'Login failed')));
      }

      if (mounted) { // Only call setState if the widget is still mounted
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isDoctor ? "Doctor Login" : "Patient Login";
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: emailController,
                decoration: const InputDecoration(labelText: "Email"),
                validator: (val) =>
                val != null && val.contains('@') ? null : "Invalid email",
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: passwordController,
                decoration: const InputDecoration(labelText: "Password"),
                obscureText: true,
                validator: (val) =>
                val != null && val.length >= 6 ? null : "Min 6 chars",
              ),
              const SizedBox(height: 20),
              loading
                  ? const CircularProgressIndicator()
                  : ElevatedButton(
                onPressed: login,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF26A69A),
                  minimumSize: const Size(double.infinity, 50),
                ),
                child:
                Text("Login as ${widget.isDoctor ? 'Doctor' : 'Patient'}"),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () {
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) =>
                              RegisterPage(isDoctor: widget.isDoctor)));
                },
                child: const Text("Don't have an account? Register"),
              )
            ],
          ),
        ),
      ),
    );
  }
}

/// ---------------- Registration Page ----------------
class RegisterPage extends StatefulWidget {
  final bool isDoctor;
  const RegisterPage({super.key, required this.isDoctor});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController nameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController extraController = TextEditingController();
  bool loading = false;

  Future<void> register() async {
    if (_formKey.currentState!.validate()) {
      setState(() => loading = true);
      try {
        final UserCredential user = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
            email: emailController.text.trim(),
            password: passwordController.text.trim());

        // --- MODIFICATION: Added name to doctor collection for display in patient list ---
        await FirebaseFirestore.instance
            .collection(widget.isDoctor ? 'doctors' : 'patients')
            .doc(user.user!.uid)
            .set({
          'name': nameController.text.trim(),
          'email': emailController.text.trim(),
          'extra': extraController.text.trim(),
        });
        // ---------------------------------------------------------------------------------

        await user.user!.sendEmailVerification();

        // Check mounted status after the final async gap
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Registration successful. Verify email!')),
        );
        Navigator.pop(context);

      } on FirebaseAuthException catch (e) {
        // Check mounted status in the catch block
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message ?? 'Error')));
      }

      if (mounted) { // Only call setState if the widget is still mounted
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isDoctor ? "Doctor Registration" : "Patient Registration";
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: nameController,
                decoration: const InputDecoration(labelText: "Name"),
                validator: (val) =>
                val != null && val.isNotEmpty ? null : "Enter name",
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: emailController,
                decoration: const InputDecoration(labelText: "Email"),
                validator: (val) =>
                val != null && val.contains('@') ? null : "Invalid email",
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: passwordController,
                decoration: const InputDecoration(labelText: "Password"),
                obscureText: true,
                validator: (val) =>
                val != null && val.length >= 6 ? null : "Min 6 chars",
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: extraController,
                decoration: InputDecoration(
                    labelText: widget.isDoctor
                        ? "Specialization"
                        : "Blood Group"),
                validator: (val) =>
                val != null && val.isNotEmpty ? null : "Enter info",
              ),
              const SizedBox(height: 20),
              loading
                  ? const CircularProgressIndicator()
                  : ElevatedButton(
                onPressed: register,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF26A69A),
                  minimumSize: const Size(double.infinity, 50),
                ),
                child: const Text("Register"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on bool {
}

/// ---------------- Patient Dashboard ----------------
class PatientDashboard extends StatefulWidget {
  final String userId;
  const PatientDashboard({super.key, required this.userId});

  @override
  State<PatientDashboard> createState() => _PatientDashboardState();
}

class _PatientDashboardState extends State<PatientDashboard> {
  int _index = 0;

  late List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      PatientHomeScreen(userId: widget.userId),
      DoctorsListScreen(userId: widget.userId),
      PatientAppointmentsScreen(userId: widget.userId),
      PatientProfileScreen(userId: widget.userId),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: "Home"),
          NavigationDestination(icon: Icon(Icons.medical_services), label: "Doctors"),
          NavigationDestination(icon: Icon(Icons.event), label: "Appointments"),
          NavigationDestination(icon: Icon(Icons.person), label: "Profile"),
        ],
      ),
    );
  }
}

/// ---------------- Doctor Dashboard ----------------
class DoctorDashboard extends StatefulWidget {
  final String userId;
  const DoctorDashboard({super.key, required this.userId});

  @override
  State<DoctorDashboard> createState() => _DoctorDashboardState();
}

class _DoctorDashboardState extends State<DoctorDashboard> {
  int _index = 0;

  late List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      DoctorHomeScreen(userId: widget.userId),
      DoctorSlotsScreen(userId: widget.userId),
      DoctorAppointmentsScreen(userId: widget.userId),
      DoctorProfileScreen(userId: widget.userId),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard), label: "Dashboard"),
          NavigationDestination(icon: Icon(Icons.access_time), label: "Slots"),
          NavigationDestination(icon: Icon(Icons.event), label: "Appointments"),
          NavigationDestination(icon: Icon(Icons.person), label: "Profile"),
        ],
      ),
    );
  }
}

/// ---------------- Patient Screens ----------------
class PatientHomeScreen extends StatelessWidget {
  final String userId;
  const PatientHomeScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0F7FA),
      appBar: AppBar(title: const Text("Patient Home")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          Card(
            child: ListTile(
              leading: Icon(Icons.favorite, color: Colors.red),
              title: Text("Track your health"),
              subtitle: Text("Monitor vitals, prescriptions & reports."),
            ),
          ),
          Card(
            child: ListTile(
              leading: Icon(Icons.medical_information, color: Colors.green),
              title: Text("Consult Doctors"),
              subtitle: Text("Find the right specialist for you."),
            ),
          ),
          Card(
            child: ListTile(
              leading: Icon(Icons.history, color: Colors.blue),
              title: Text("Appointment History"),
              subtitle: Text("View past & upcoming visits."),
            ),
          ),
        ],
      ),
    );
  }
}

class DoctorsListScreen extends StatelessWidget {

  final String userId;
  const DoctorsListScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0F7FA),
      appBar: AppBar(title: const Text("Available Doctors")),
      // --- MODIFICATION: Fetching real doctor data from Firestore ---
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('doctors').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final doctors = snapshot.data!.docs;
          if (doctors.isEmpty) return const Center(child: Text("No doctors registered yet"));
          return ListView.builder(
            itemCount: doctors.length,
            itemBuilder: (context, index) {
              final doc = doctors[index];
              return Card(
                margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(doc['name']),
                  subtitle: Text(doc['extra']), // 'extra' is specialization
                  trailing: ElevatedButton(
                    child: const Text("Book"),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          // Passing both the doctor's UID (id) and their name for display
                            builder: (_) => BookingScreen(
                                doctorId: doc.id,
                                doctorName: doc['name'],
                                userId: userId
                            )
                        ),
                      );
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
      // ---------------------------------------------------------------------------------
    );
  }
}

class BookingScreen extends StatefulWidget {
  // --- MODIFICATION: Added doctorId field ---
  final String doctorId;
  final String doctorName;
  final String userId;
  const BookingScreen({super.key, required this.doctorId, required this.doctorName, required this.userId});
  // ------------------------------------------

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final List<String> slots = [
    "10:00 AM", "10:30 AM", "11:00 AM", "11:30 AM",
    "12:00 PM", "12:30 PM", "1:00 PM", "1:30 PM"
  ];

  String? selectedSlot;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0F7FA),
      appBar: AppBar(title: Text("Book with ${widget.doctorName}")),
      body: ListView.builder(
        itemCount: slots.length,
        itemBuilder: (context, index) {
          final slot = slots[index];
          final isSelected = slot == selectedSlot;
          return ListTile(
            title: Text(slot),
            trailing: isSelected
                ? const Text("Requested", style: TextStyle(color: Colors.orange))
                : ElevatedButton(
              onPressed: () async {
                setState(() => selectedSlot = slot);

                // --- MODIFICATION: Saving doctorId and doctorName to the appointment ---
                await FirebaseFirestore.instance.collection('appointments').add({
                  'patientId': widget.userId,
                  'doctorId': widget.doctorId, // Use the unique ID
                  'doctorName': widget.doctorName, // Keep the name for display
                  'slot': slot,
                  'status': 'on hold',
                });
                // ------------------------------------------------------------------------

                // Check mounted status after the final async gap
                if (!mounted) return;

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("Requested $slot with ${widget.doctorName}")),
                );
              },
              child: const Text("Book"),
            ),
          );
        },
      ),
    );
  }
}

class PatientAppointmentsScreen extends StatelessWidget {
  final String userId;
  const PatientAppointmentsScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0F7FA),
      appBar: AppBar(title: const Text("My Appointments")),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('appointments')
            .where('patientId', isEqualTo: userId)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final appointments = snapshot.data!.docs;
          if (appointments.isEmpty) return const Center(child: Text("No appointments yet"));
          return ListView.builder(
            itemCount: appointments.length,
            itemBuilder: (context, index) {
              final apt = appointments[index];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.event_available),
                  title: Text("Doctor: ${apt['doctorName']}"),
                  subtitle: Text("Time: ${apt['slot']}\nStatus: ${apt['status']}"),
                  trailing: apt['status'] != 'booked'
                      ? ElevatedButton(
                    onPressed: () async {
                      await FirebaseFirestore.instance
                          .collection('appointments')
                          .doc(apt.id)
                          .delete();
                    },
                    child: const Text("Cancel"),
                  )
                      : null,
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class PatientProfileScreen extends StatelessWidget {
  final String userId;
  const PatientProfileScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0F7FA),
      appBar: AppBar(title: const Text("Patient Profile")),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('patients').doc(userId).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final data = snapshot.data!;
          return ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.person),
                title: const Text("Name"),
                subtitle: Text(data['name']),
              ),
              ListTile(
                leading: const Icon(Icons.email),
                title: const Text("Email"),
                subtitle: Text(data['email']),
              ),
              ListTile(
                leading: const Icon(Icons.info),
                title: const Text("Extra Info"),
                subtitle: Text(data['extra']),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// ---------------- Doctor Screens ----------------
class DoctorHomeScreen extends StatelessWidget {
  final String userId;
  const DoctorHomeScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFB2DFDB),
      appBar: AppBar(title: const Text("Doctor Dashboard")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          Card(
            child: ListTile(
              leading: Icon(Icons.people, color: Colors.green),
              title: Text("Manage Patients"),
              subtitle: Text("View patient list and records."),
            ),
          ),
          Card(
            child: ListTile(
              leading: Icon(Icons.schedule, color: Colors.blue),
              title: Text("Manage Slots"),
              subtitle: Text("Enable or disable available timings."),
            ),
          ),
          Card(
            child: ListTile(
              leading: Icon(Icons.event, color: Colors.orange),
              title: Text("Appointments"),
              subtitle: Text("Check upcoming patient visits."),
            ),
          ),
        ],
      ),
    );
  }
}

class DoctorSlotsScreen extends StatefulWidget {
  final String userId;
  const DoctorSlotsScreen({super.key, required this.userId});

  @override
  State<DoctorSlotsScreen> createState() => _DoctorSlotsScreenState();
}

class _DoctorSlotsScreenState extends State<DoctorSlotsScreen> {
  final List<String> slots = [
    "10:00 AM", "10:30 AM", "11:00 AM", "11:30 AM",
    "12:00 PM", "12:30 PM", "1:00 PM", "1:30 PM"
  ];
  final Set<String> unavailableSlots = {};

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFB2DFDB),
      appBar: AppBar(title: const Text("Manage Slots")),
      body: ListView.builder(
        itemCount: slots.length,
        itemBuilder: (context, index) {
          final slot = slots[index];
          final isAvailable = !unavailableSlots.contains(slot);
          return SwitchListTile(
            title: Text(slot),
            subtitle: Text(isAvailable ? "Available" : "Unavailable"),
            value: isAvailable,
            onChanged: (val) {
              setState(() {
                if (val) {
                  unavailableSlots.remove(slot);
                } else {
                  unavailableSlots.add(slot);
                }
              });
            },
          );
        },
      ),
    );
  }
}

class DoctorAppointmentsScreen extends StatelessWidget {
  final String userId;
  const DoctorAppointmentsScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFB2DFDB),
      appBar: AppBar(title: const Text("Patient Appointments")),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('appointments')
        // --- MODIFICATION: Querying by 'doctorId' which now holds the UID ---
            .where('doctorId', isEqualTo: userId)
        // --------------------------------------------------------------------
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final appointments = snapshot.data!.docs;
          if (appointments.isEmpty) return const Center(child: Text("No appointments"));
          return ListView.builder(
            itemCount: appointments.length,
            itemBuilder: (context, index) {
              final apt = appointments[index];
              return Card(
                child: ListTile(
                  title: Text("Patient: ${apt['patientId']}"), // Ideally, you'd fetch the patient's name here
                  subtitle: Text("Time: ${apt['slot']}\nStatus: ${apt['status']}"),
                  trailing: apt['status'] == 'on hold'
                      ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ElevatedButton(
                        onPressed: () async {
                          await FirebaseFirestore.instance
                              .collection('appointments')
                              .doc(apt.id)
                              .update({'status': 'booked'});
                        },
                        child: const Text("Accept"),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                        onPressed: () async {
                          await FirebaseFirestore.instance
                              .collection('appointments')
                              .doc(apt.id)
                              .delete();
                        },
                        child: const Text("Reject"),
                      ),
                    ],
                  )
                      : Text(apt['status'], style: const TextStyle(color: Colors.green)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class DoctorProfileScreen extends StatelessWidget {
  final String userId;
  const DoctorProfileScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFB2DFDB),
      appBar: AppBar(title: const Text("Doctor Profile")),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('doctors').doc(userId).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final data = snapshot.data!;
          return ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.person),
                title: const Text("Name"),
                subtitle: Text(data['name']),
              ),
              ListTile(
                leading: const Icon(Icons.medical_services),
                title: const Text("Specialization"),
                subtitle: Text(data['extra']),
              ),
              ListTile(
                leading: const Icon(Icons.email),
                title: const Text("Email"),
                subtitle: Text(data['email']),
              ),
            ],
          );
        },
      ),
    );
  }
}