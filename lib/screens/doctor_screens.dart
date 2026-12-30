import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// ignore_for_file: use_build_context_synchronously

// ---------------- Doctor Dashboard ----------------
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

// ---------------- Doctor Sub-Screens ----------------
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
    "10:00 AM",
    "10:30 AM",
    "11:00 AM",
    "11:30 AM",
    "12:00 PM",
    "12:30 PM",
    "1:00 PM",
    "1:30 PM"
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
                // NOTE: In a real app, this state change would update the
                // 'doctors/{doctorId}/slots' subcollection in Firestore.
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

  // Helper function to update the appointment status (Accept/Reject)
  Future<void> updateAppointmentStatus(String docId, String status) async {
    // Rejection of a paid appointment should initiate a refund too,
    // but here we assume 'requested' status means paid, so we just set status.
    await FirebaseFirestore.instance
        .collection('appointments')
        .doc(docId)
        .update({'status': status});
  }

  // --- REQUIRED LOGIC: Function to cancel and initiate refund ---
  Future<void> cancelAndRefundAppointment(
      BuildContext context, String docId) async {
    // 1. Simulate the refund initiation by updating Firestore
    // This server-side update would normally be done via a Cloud Function
    await FirebaseFirestore.instance
        .collection('appointments')
        .doc(docId)
        .update({
      'status': 'cancelled_by_doctor', // New status for doctor cancellation
      'paymentStatus': 'refund_in_process', // New status for refund
      'cancellationReason': 'Doctor Emergency',
      'cancelledAt': FieldValue.serverTimestamp(),
    });

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Appointment Cancelled. Refund initiated for the patient."),
        backgroundColor: Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFB2DFDB),
      appBar: AppBar(title: const Text("Patient Appointments")),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('appointments')
            .where('doctorId', isEqualTo: userId)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final appointments = snapshot.data!.docs;
          if (appointments.isEmpty) {
            return const Center(child: Text("No appointments"));
          }
          return ListView.builder(
            itemCount: appointments.length,
            itemBuilder: (context, index) {
              final apt = appointments[index];
              final status = apt['status'];
              final paymentStatus = apt['paymentStatus'];
              final docId = apt.id;

              Widget trailingWidget;

              if (status == 'requested' && paymentStatus == 'paid') {
                // Patient has paid, doctor needs to accept or reject
                trailingWidget = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ElevatedButton(
                      onPressed: () => updateAppointmentStatus(docId, 'booked'),
                      child: const Text("Accept"),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () => updateAppointmentStatus(docId, 'rejected'),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade300),
                      child: const Text("Reject"),
                    ),
                  ],
                );
              } else if (status == 'booked') {
                // Appointment is booked, doctor can cancel (with refund)
                trailingWidget = ElevatedButton(
                  onPressed: () => cancelAndRefundAppointment(context, docId),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                  child: const Text("Cancel (Refund)"),
                );
              } else {
                trailingWidget = Text(status.toUpperCase(),
                    style: TextStyle(
                        color: status == 'booked'
                            ? Colors.green
                            : Colors.grey));
              }

              return Card(
                child: ListTile(
                  title: Text("Patient ID: ${apt['patientId']}"),
                  subtitle: Text(
                      "Time: ${apt['slot']}\nStatus: $status\nPayment: $paymentStatus"),
                  trailing: trailingWidget,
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
        stream: FirebaseFirestore.instance
            .collection('doctors')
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
                leading: const Icon(Icons.medical_services),
                title: const Text("Specialization"),
                subtitle: Text(data['extra']), // 'extra' is specialization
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