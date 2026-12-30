import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart'; // Ensure this package is in pubspec.yaml

// ignore_for_file: use_build_context_synchronously

// --- MOCK DATA SIMULATION: Mahatma Gandhi Hospital, Narasaraopet ---
// These are the MGH doctors displayed by default
final List<Map<String, String>> mockNarasaraopetDoctors = [
  {
    'id': 'mgh_cardio_001',
    'name': 'Dr. P. Ramana Rao',
    'extra': 'Cardiologist',
    'source': 'MGH Staff'
  },
  {
    'id': 'mgh_ortho_002',
    'name': 'Dr. K. Sreenu',
    'extra': 'Orthopedic Surgeon',
    'source': 'MGH Staff'
  },
  {
    'id': 'mgh_paedia_003',
    'name': 'Dr. M. Lakshmi',
    'extra': 'Pediatrician',
    'source': 'MGH Staff'
  },
  {
    'id': 'mgh_general_004',
    'name': 'Dr. V. Hari Krishna',
    'extra': 'General Medicine',
    'source': 'MGH Staff'
  },
];

// --- Mock UPI QR Code Link Simulation ---
const String mockUpiPaymentLink =
    'upi://pay?pa=MGMHospital@upi&pn=MGMHospital&mc=0000&tid=TXN123456789&am=500.00&cu=INR';

// ---------------- Patient Dashboard ----------------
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
          NavigationDestination(
              icon: Icon(Icons.medical_services), label: "Doctors"),
          NavigationDestination(icon: Icon(Icons.event), label: "Appointments"),
          NavigationDestination(icon: Icon(Icons.person), label: "Profile"),
        ],
      ),
    );
  }
}

// ---------------- Patient Sub-Screens ----------------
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
      // StreamBuilder fetches all doctors registered through the app
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('doctors').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          // 1. Get live registered doctors
          final liveDoctors = snapshot.data!.docs.map((doc) => {
            'id': doc.id,
            'name': doc['name'] as String,
            'extra': doc['extra'] as String, // 'extra' is specialization
            'source': 'App Registered',
          });

          // 2. Combine mock MGH data and live registered data
          final List<Map<String, String>> combinedDoctors = [
            ...mockNarasaraopetDoctors,
            ...liveDoctors,
          ];

          if (combinedDoctors.isEmpty) {
            return const Center(child: Text("No doctors registered yet"));
          }

          return ListView.builder(
            itemCount: combinedDoctors.length,
            itemBuilder: (context, index) {
              final doc = combinedDoctors[index];
              return Card(
                margin:
                const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(doc['name']!),
                  subtitle: Text(
                      "${doc['extra']!} (${doc['source']!})"), // Show source
                  trailing: ElevatedButton(
                    child: const Text("Book"),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BookingScreen(
                            doctorId: doc['id']!,
                            doctorName: doc['name']!,
                            userId: userId,
                          ),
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
    );
  }
}

class BookingScreen extends StatefulWidget {
  final String doctorId;
  final String doctorName;
  final String userId;
  const BookingScreen(
      {super.key,
        required this.doctorId,
        required this.doctorName,
        required this.userId});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final List<String> slots = [
    "10:00 AM",
    "10:30 AM",
    "11:00 AM",
    "11:30 AM",
    "12:00 PM",
    "12:30 PM",
    "1:00 PM",
    "1:30 PM"
  ];

  // Map to hold slots that the current patient has initiated payment for
  final Map<String, String> pendingPaymentSlots = {};

  Future<void> bookSlot(String slot) async {
    // 1. Create a preliminary appointment entry (status: requested, paymentStatus: pending)
    final appointmentRef =
    await FirebaseFirestore.instance.collection('appointments').add({
      'patientId': widget.userId,
      'doctorId': widget.doctorId,
      'doctorName': widget.doctorName,
      'slot': slot,
      'status': 'requested',
      'slotTime': FieldValue.serverTimestamp(),
      'paymentStatus': 'pending',
      'paymentId': '',
      'createdAt': FieldValue.serverTimestamp(),
    });

    // 2. Save the appointment ID locally to mark it for payment
    pendingPaymentSlots[slot] = appointmentRef.id;

    // 3. Navigate to the payment screen
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PaymentScreen(
          appointmentId: appointmentRef.id,
          doctorName: widget.doctorName,
          slot: slot,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0F7FA),
      appBar: AppBar(title: Text("Book with ${widget.doctorName}")),
      // StreamBuilder checks for existing appointments for this doctor
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('appointments')
            .where('doctorId', isEqualTo: widget.doctorId)
            .where('status', isNotEqualTo: 'rejected')
            .where('status', isNotEqualTo: 'cancelled_by_doctor')
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          // Get the set of currently held/booked slots for this doctor
          final Set<String> unavailableSlots = snapshot.data!.docs
              .map((doc) => doc['slot'] as String)
              .toSet();

          return ListView.builder(
            itemCount: slots.length,
            itemBuilder: (context, index) {
              final slot = slots[index];
              final isUnavailable = unavailableSlots.contains(slot);
              final isPaymentPending = pendingPaymentSlots.containsKey(slot);

              Widget trailingWidget;

              if (isUnavailable) {
                trailingWidget = const Text("Unavailable",
                    style: TextStyle(color: Colors.red));
              } else if (isPaymentPending) {
                trailingWidget = ElevatedButton(
                  onPressed: () {
                    // Navigate back to payment screen for pending payment
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PaymentScreen(
                          appointmentId: pendingPaymentSlots[slot]!,
                          doctorName: widget.doctorName,
                          slot: slot,
                        ),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange.shade300),
                  child: const Text("Pay Now"),
                );
              } else {
                trailingWidget = ElevatedButton(
                  onPressed: () => bookSlot(slot),
                  child: const Text("Book"),
                );
              }

              return ListTile(
                title: Text(slot),
                trailing: trailingWidget,
              );
            },
          );
        },
      ),
    );
  }
}

// ---------------- Payment Screen ----------------
class PaymentScreen extends StatelessWidget {
  final String appointmentId;
  final String doctorName;
  final String slot;
  final double fee = 500.00; // Mock fee

  const PaymentScreen({
    super.key,
    required this.appointmentId,
    required this.doctorName,
    required this.slot,
  });

  Future<void> simulatePayment(BuildContext context) async {
    // 1. Simulate opening a payment app (or a UPI link)
    // NOTE: This will try to open a UPI app/browser link. It won't actually charge money.
    try {
      // The launchUrl call is CORRECT and uses the globally imported function.
      if (!await launchUrl(Uri.parse(mockUpiPaymentLink))) {
        // Fallback message if UPI link fails to launch
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  "Could not launch UPI link. Payment is assumed successful for demo.")),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error launching UPI link: $e")),
      );
    }

    // --- REALISTIC SIMULATION: Update Firestore after "payment success" ---
    // The status remains 'requested' but payment is 'paid'. Doctor must accept it.
    await FirebaseFirestore.instance
        .collection('appointments')
        .doc(appointmentId)
        .update({
      'status': 'requested',
      'paymentStatus': 'paid',
      'paymentId': 'UPI_TXN_SUCCESS_${DateTime.now().millisecondsSinceEpoch}',
    });

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content:
        Text("Payment Successful! Waiting for doctor confirmation."),
        backgroundColor: Colors.green,
      ),
    );

    // Pop back to the Doctor List/Appointment Screen
    Navigator.popUntil(context, (route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Complete Payment")),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                "Appointment with ${doctorName} at ${slot}",
                textAlign: TextAlign.center,
                style:
                const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              Text(
                "Consultation Fee: ₹${fee.toStringAsFixed(2)}",
                style: const TextStyle(fontSize: 24, color: Colors.green),
              ),
              const SizedBox(height: 30),
              const Text(
                "Scan the QR Code to Pay (Mahatma Gandhi Hospital)",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 20),
              // --- MOCK QR CODE IMAGE ---
              // Using a placeholder image URL for a realistic visual
              Image.network(
                'https://i.ibb.co/6803h0K/mock-upi-qr-code.png',
                height: 250,
                width: 250,
              ),
              const SizedBox(height: 40),
              ElevatedButton.icon(
                onPressed: () => simulatePayment(context),
                icon: const Icon(Icons.payment),
                label: const Text(
                  "Pay Now (Simulated)",
                  style: TextStyle(fontSize: 18),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00BFA5),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
              const SizedBox(height: 15),
              TextButton(
                onPressed: () {
                  // Simply pops back, leaving the 'requested' (pending payment) appointment in the DB
                  Navigator.pop(context);
                },
                child: const Text("Cancel and Go Back"),
              )
            ],
          ),
        ),
      ),
    );
  }

// --- ERROR LINE REMOVED: Future<bool> launchUrl(Uri parse) async {} ---
// The error was caused by placing this custom, empty function definition here.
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
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final appointments = snapshot.data!.docs;
          if (appointments.isEmpty) {
            return const Center(child: Text("No appointments yet"));
          }
          return ListView.builder(
            itemCount: appointments.length,
            itemBuilder: (context, index) {
              final apt = appointments[index];
              final status = apt['status'];
              final paymentStatus = apt['paymentStatus'];

              Icon leadingIcon;
              Color statusColor;
              String displayStatus;

              if (status == 'booked') {
                leadingIcon = const Icon(Icons.check_circle);
                statusColor = Colors.green;
                displayStatus = "Confirmed";
              } else if (status == 'cancelled_by_doctor') {
                leadingIcon = const Icon(Icons.cancel);
                statusColor = Colors.red;
                displayStatus = "Cancelled by Doctor";
              } else if (status == 'requested') {
                leadingIcon = const Icon(Icons.access_time);
                statusColor = Colors.orange;
                displayStatus = "Pending Doctor Approval";
              } else {
                leadingIcon = const Icon(Icons.close);
                statusColor = Colors.grey;
                displayStatus = status;
              }

              String displayPayment = paymentStatus;
              if (paymentStatus == 'refund_in_process') {
                // REQUIRED LOGIC: Display refund status clearly
                displayPayment = "Refund in Process (3-7 days)";
              }

              return Card(
                child: ListTile(
                  leading: leadingIcon,
                  title: Text("Doctor: ${apt['doctorName']}"),
                  subtitle: Text(
                      "Time: ${apt['slot']}\nStatus: $displayStatus\nPayment: $displayPayment",
                      style: TextStyle(color: statusColor)),
                  trailing: status == 'requested' && paymentStatus == 'pending'
                      ? ElevatedButton(
                    onPressed: () {
                      // Reroute patient to payment if payment is still pending
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PaymentScreen(
                            appointmentId: apt.id,
                            doctorName: apt['doctorName'],
                            slot: apt['slot'],
                          ),
                        ),
                      );
                    },
                    child: const Text("Pay Now"),
                  )
                      : status != 'booked' &&
                      paymentStatus != 'refund_in_process'
                      ? ElevatedButton(
                    onPressed: () async {
                      // Allow cancellation if not booked or refunding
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
        stream: FirebaseFirestore.instance
            .collection('patients')
            .doc(userId)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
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
                title: const Text("Blood Group"),
                subtitle: Text(data['extra']), // 'extra' is bloodGroup
              ),
            ],
          );
        },
      ),
    );
  }
}