import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'pdf_download.dart';
import 'firebase_backend.dart';

const _dcBlue = Color(0xFF293A9B);

class DiagnosticCenterAccessPage extends StatefulWidget {
  const DiagnosticCenterAccessPage({super.key});
  @override
  State<DiagnosticCenterAccessPage> createState() => _DiagnosticCenterAccessPageState();
}

class _DiagnosticCenterAccessPageState extends State<DiagnosticCenterAccessPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _hours = TextEditingController();
  final _tests = TextEditingController();
  final _prices = TextEditingController();
  final _photo = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String _error = '';

  @override
  void dispose() {
    for (final c in [_email,_password,_name,_phone,_address,_hours,_tests,_prices,_photo]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() { _busy = true; _error = ''; });
    try {
      final auth = FirebaseAuth.instance;
      if (_register) {
        if ([_name,_phone,_address,_hours,_tests].any((c) => c.text.trim().isEmpty)) {
          throw Exception('Complete all required center details.');
        }
        // If an earlier registration attempt created the Auth account but the
        // Firestore write failed, reuse that signed-in account instead of
        // failing with email-already-in-use on retry.
        final signedInUser = auth.currentUser;
        final user = signedInUser != null &&
                signedInUser.email?.toLowerCase() == _email.text.trim().toLowerCase()
            ? signedInUser
            : (await auth.createUserWithEmailAndPassword(
                email: _email.text.trim(), password: _password.text))
                .user!;
        final uid = user.uid;
        await user.updateDisplayName(_name.text.trim());
        // Save the user role and center listing atomically. Firestore rules use
        // getAfter(users/{uid}) to verify the diagnostic-center role in this batch.
        final batch = FirebaseFirestore.instance.batch();
        batch.set(FirebaseFirestore.instance.collection('users').doc(uid), {
          'uid': uid, 'name': _name.text.trim(), 'email': _email.text.trim().toLowerCase(),
          'phone': _phone.text.trim(), 'accountType': 'diagnostic_center',
          'createdAt': FieldValue.serverTimestamp(),
        });
        batch.set(FirebaseFirestore.instance.collection('diagnosticCenters').doc(uid), {
          'ownerUid': uid, 'centerName': _name.text.trim(), 'email': _email.text.trim().toLowerCase(),
          'phone': _phone.text.trim(), 'address': _address.text.trim(), 'hours': _hours.text.trim(),
          'tests': _tests.text.split(',').map((e)=>e.trim()).where((e)=>e.isNotEmpty).toList(),
          'prices': _prices.text.trim(), 'photoUrl': _photo.text.trim(),
          'createdAt': FieldValue.serverTimestamp(), 'active': true,
        });
        await batch.commit();
      } else {
        final credential = await auth.signInWithEmailAndPassword(email: _email.text.trim(), password: _password.text);
        final profile = await FirebaseFirestore.instance.collection('users').doc(credential.user!.uid).get();
        if (profile.data()?['accountType'] != 'diagnostic_center') {
          await auth.signOut();
          throw Exception('This account is not registered as a Diagnostic Center.');
        }
      }
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const DiagnosticCenterDashboard()), (_) => false);
    } catch (e) { if (mounted) setState(()=>_error = e.toString().replaceFirst('Exception: ','')); }
    finally { if (mounted) setState(()=>_busy=false); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEEF0FF),
      appBar: AppBar(title: const Text('Diagnostic Center')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _register ? 'Create Diagnostic Center Account' : 'Diagnostic Center Login',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: _dcBlue),
                    ),
                    const SizedBox(height: 18),
                    if (_register) ...[
                      _field(_name, 'Center name'),
                      _field(_phone, 'Contact number'),
                      _field(_address, 'Address'),
                      _field(_hours, 'Operating hours / timings'),
                      _field(_tests, 'Available tests (comma separated)'),
                      _field(_prices, 'Test prices (optional)'),
                      _field(_photo, 'Center photo URL (optional)'),
                    ],
                    _field(_email, 'Email', type: TextInputType.emailAddress),
                    _field(_password, 'Password', secret: true),
                    if (_error.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(_error, style: const TextStyle(color: Colors.red)),
                      ),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy ? const CircularProgressIndicator() : Text(_register ? 'Create account' : 'Login'),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _register = !_register),
                      child: Text(_register ? 'Already registered? Login' : 'Create a new center account'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController c,String label,{bool secret=false,TextInputType? type}) => Padding(padding:const EdgeInsets.only(bottom:12),child:TextField(controller:c, obscureText:secret, keyboardType:type, decoration:InputDecoration(labelText:label,border:const OutlineInputBorder())));
}

class DiagnosticCenterDashboard extends StatefulWidget {
  const DiagnosticCenterDashboard({super.key});

  @override
  State<DiagnosticCenterDashboard> createState() => _DiagnosticCenterDashboardState();
}

class _DiagnosticCenterDashboardState extends State<DiagnosticCenterDashboard> {
  int _selectedPage = 0;
  static const Color _navy = Color(0xFF293A9B);
  static const Color _purple = Color(0xFF6255B7);
  static const Color _pale = Color(0xFFF4F6FF);

  final List<_DiagnosticNavItem> _items = const [
    _DiagnosticNavItem('Dashboard', Icons.dashboard_rounded),
    _DiagnosticNavItem('Incoming Requests', Icons.assignment_rounded),
    _DiagnosticNavItem('Home Collection', Icons.home_work_rounded),
    _DiagnosticNavItem('Reports', Icons.description_rounded),
    _DiagnosticNavItem('Center Profile', Icons.business_rounded),
  ];

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const DiagnosticCenterAccessPage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: Text('Please sign in again.')));
    }

    final db = FirebaseFirestore.instance;
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: db.collection('diagnosticCenters').doc(uid).snapshots(),
      builder: (context, centerSnapshot) {
        final center = centerSnapshot.data?.data() ?? <String, dynamic>{};
        final centerName = '${center['centerName'] ?? 'Diagnostic Center'}';
        final photoUrl = '${center['photoUrl'] ?? ''}';

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: db.collection('diagnosticRequests')
              .where('centerUid', isEqualTo: uid).snapshots(),
          builder: (context, requestSnapshot) {
            if (requestSnapshot.hasError) {
              return Scaffold(
                body: Center(child: Text('Could not load requests: ${requestSnapshot.error}')),
              );
            }
            final docs = requestSnapshot.data?.docs.toList() ?? [];
            docs.sort((a, b) =>
                ((b.data()['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0)
                    .compareTo((a.data()['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0));

            final pending = docs.where((d) => (d.data()['status'] ?? 'Pending') == 'Pending').length;
            final scheduled = docs.where((d) => d.data()['status'] == 'Collection Scheduled').length;
            final ready = docs.where((d) => d.data()['status'] == 'Report Ready').length;

            return LayoutBuilder(builder: (context, constraints) {
              final wide = constraints.maxWidth >= 760;
              final content = _buildMainContent(
                centerName: centerName,
                docs: docs,
                pending: pending,
                scheduled: scheduled,
                ready: ready,
                center: center,
                centerSnapshot: centerSnapshot,
                requestLoading: !requestSnapshot.hasData,
              );

              if (wide) {
                return Scaffold(
                  backgroundColor: _pale,
                  body: Row(children: [
                    _buildSidebar(centerName, photoUrl, wide: true),
                    Expanded(child: Column(children: [
                      _buildTopBar(centerName),
                      Expanded(child: content),
                    ])),
                  ]),
                );
              }

              return Scaffold(
                backgroundColor: _pale,
                drawer: Drawer(child: _buildSidebar(centerName, photoUrl, wide: false)),
                appBar: AppBar(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF172554),
                  elevation: 0,
                  title: Text(_items[_selectedPage].title),
                  actions: [IconButton(onPressed: _logout, icon: const Icon(Icons.logout))],
                ),
                body: content,
              );
            });
          },
        );
      },
    );
  }

  Widget _buildSidebar(String centerName, String photoUrl, {required bool wide}) {
    return Container(
      width: wide ? 248 : double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_navy, _purple, Color(0xFF393B82)],
        ),
      ),
      child: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 25),
          Center(
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
              ),
              clipBehavior: Clip.antiAlias,
              child: photoUrl.startsWith('http')
                  ? Image.network(photoUrl, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(Icons.biotech, size: 42, color: _navy))
                  : const Icon(Icons.biotech, size: 42, color: _navy),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text(centerName, textAlign: TextAlign.center,
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 34),
          for (var i = 0; i < _items.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Material(
                color: _selectedPage == i ? const Color(0xFF7886E8).withOpacity(.62) : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: ListTile(
                  dense: true,
                  leading: Icon(_items[i].icon, color: Colors.white, size: 21),
                  title: Text(_items[i].title,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 14)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  onTap: () => setState(() => _selectedPage = i),
                ),
              ),
            ),
          const Spacer(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.white70),
            title: const Text('Logout', style: TextStyle(color: Colors.white70)),
            onTap: _logout,
          ),
          const SizedBox(height: 12),
        ]),
      ),
    );
  }

  Widget _buildTopBar(String centerName) {
    return Container(
      height: 76,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      color: Colors.white,
      child: Row(children: [
        Text(_items[_selectedPage].title,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Color(0xFF26345F))),
        const Spacer(),
        const Icon(Icons.verified_user_outlined, color: Color(0xFF64748B), size: 20),
        const SizedBox(width: 10),
        Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(centerName, style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF26345F))),
          const Text('Diagnostic Center', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
        ]),
        const SizedBox(width: 14),
        IconButton(onPressed: _logout, tooltip: 'Logout', icon: const Icon(Icons.logout, color: Color(0xFF64748B))),
      ]),
    );
  }

  Widget _buildMainContent({
    required String centerName,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    required int pending,
    required int scheduled,
    required int ready,
    required Map<String, dynamic> center,
    required AsyncSnapshot<DocumentSnapshot<Map<String, dynamic>>> centerSnapshot,
    required bool requestLoading,
  }) {
    final visibleDocs = switch (_selectedPage) {
      2 => docs.where((d) => d.data()['homeCollection'] == true).toList(),
      3 => docs.where((d) => d.data()['status'] == 'Report Ready').toList(),
      1 => docs,
      _ => <QueryDocumentSnapshot<Map<String, dynamic>>>[],
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_selectedPage == 0) ...[
              Text('Hello, $centerName', style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w700, color: Color(0xFF172554))),
              const SizedBox(height: 5),
              const Text('Manage your diagnostic services from one place.', style: TextStyle(color: Color(0xFF64748B))),
              const SizedBox(height: 22),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(25),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [_navy, _purple]),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(children: [
                  const Icon(Icons.biotech_rounded, color: Colors.white, size: 42),
                  const SizedBox(width: 18),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Your diagnostic center, at a glance', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 7),
                    const Text('Review patient requests, coordinate sample collection and publish test results.', style: TextStyle(color: Colors.white70)),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: _navy, backgroundColor: Colors.white, side: BorderSide.none),
                      onPressed: () => setState(() => _selectedPage = 1),
                      icon: const Icon(Icons.assignment_outlined),
                      label: const Text('View incoming requests'),
                    ),
                  ])),
                ]),
              ),
              const SizedBox(height: 24),
              const Text('Overview', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF172554))),
              const SizedBox(height: 12),
              LayoutBuilder(builder: (context, box) {
                final columns = box.maxWidth > 760 ? 4 : (box.maxWidth > 450 ? 2 : 1);
                return GridView.count(
                  crossAxisCount: columns,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: columns == 1 ? 3.4 : 1.8,
                  children: [
                    _summaryCard('Total requests', '${docs.length}', Icons.people_alt_outlined, const Color(0xFF293A9B)),
                    _summaryCard('Pending', '$pending', Icons.pending_actions, const Color(0xFFF59E0B)),
                    _summaryCard('Home collections', '$scheduled', Icons.home_work_outlined, const Color(0xFF0891B2)),
                    _summaryCard('Reports ready', '$ready', Icons.task_alt, const Color(0xFF16A34A)),
                  ],
                );
              }),
              const SizedBox(height: 24),
              Row(children: [
                const Expanded(child: Text('Recent requests', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF172554)))),
                TextButton(onPressed: () => setState(() => _selectedPage = 1), child: const Text('View all')),
              ]),
              if (requestLoading) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
              else if (docs.isEmpty) _emptyState('No patient requests yet.'),
              for (final doc in docs.take(4)) _CenterRequestCard(doc: doc),
            ] else if (_selectedPage == 4) ...[
              const Text('Center profile', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700, color: Color(0xFF172554))),
              const SizedBox(height: 16),
              Card(color: Colors.white, child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if ('${center['photoUrl'] ?? ''}'.startsWith('http')) ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network('${center['photoUrl']}', height: 150, width: 220, fit: BoxFit.cover)),
                Text(centerName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Text('Address: ${center['address'] ?? 'Not provided'}'),
                Text('Contact: ${center['phone'] ?? 'Not provided'}'),
                Text('Email: ${center['email'] ?? 'Not provided'}'),
                Text('Operating hours: ${center['hours'] ?? 'Not provided'}'),
                Text('Available tests: ${((center['tests'] as List?) ?? []).join(', ')}'),
                if ('${center['prices'] ?? ''}'.isNotEmpty) Text('Test prices: ${center['prices']}'),
                if (centerSnapshot.hasError) Text('Could not load profile: ${centerSnapshot.error}', style: const TextStyle(color: Colors.red)),
              ]))),
            ] else ...[
              Text(_items[_selectedPage].title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700, color: Color(0xFF172554))),
              const SizedBox(height: 6),
              Text(_selectedPage == 2 ? 'Requests that include home sample collection.' : _selectedPage == 3 ? 'Published diagnostic results.' : 'Review and update patient test requests.', style: const TextStyle(color: Color(0xFF64748B))),
              const SizedBox(height: 16),
              if (requestLoading) const Center(child: CircularProgressIndicator())
              else if (visibleDocs.isEmpty) _emptyState('Nothing to show here yet.'),
              for (final doc in visibleDocs) _CenterRequestCard(doc: doc),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _summaryCard(String title, String value, IconData icon, Color color) {
    return Card(
      color: Colors.white,
      elevation: 0.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(color: color.withOpacity(.11), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color)),
          const SizedBox(width: 12),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Color(0xFF172554))),
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          ])),
        ]),
      ),
    );
  }

  Widget _emptyState(String message) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(26),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
    child: Column(children: [const Icon(Icons.inbox_outlined, size: 36, color: Color(0xFF94A3B8)), const SizedBox(height: 8), Text(message, style: const TextStyle(color: Color(0xFF64748B)))]),
  );
}

class _DiagnosticNavItem {
  const _DiagnosticNavItem(this.title, this.icon);
  final String title;
  final IconData icon;
}

class _CenterRequestCard extends StatelessWidget {
  const _CenterRequestCard({required this.doc});
  final QueryDocumentSnapshot<Map<String,dynamic>> doc;
  @override
  Widget build(BuildContext context){
    final d=doc.data(); final status='${d['status']??'Pending'}';
    return Card(margin:const EdgeInsets.only(top:12),child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('${d['patientName']??'Patient'}',style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
      Text('Test: ${d['testName']??''}'), Text('Home collection: ${d['homeCollection']==true?'Requested':'No'}'),
      if('${d['prescriptionUrl']??''}'.isNotEmpty) TextButton(onPressed:()=>_openUrl(context,'${d['prescriptionUrl']}'),child:const Text('View prescription attachment')),
      Text('Status: $status'),
      Wrap(spacing:8,children:[
        if(status=='Pending') ...[
          OutlinedButton(onPressed:()=>doc.reference.update({'status':'Accepted','updatedAt':FieldValue.serverTimestamp()}),child:const Text('Accept')),
          OutlinedButton(onPressed:()=>doc.reference.update({'status':'Rejected','updatedAt':FieldValue.serverTimestamp()}),child:const Text('Reject')),
        ],
        if(status=='Accepted') OutlinedButton(onPressed:()=>_schedule(context,doc),child:const Text('Schedule collection')),
        if(status=='Collection Scheduled') OutlinedButton(onPressed:()=>doc.reference.update({'status':'Sample Collected','updatedAt':FieldValue.serverTimestamp()}),child:const Text('Mark sample collected')),
        if(status=='Sample Collected') OutlinedButton(onPressed:()=>_report(context,doc),child:const Text('Upload result details')),
      ]),
    ])));
  }
  Future<void> _schedule(BuildContext context,QueryDocumentSnapshot<Map<String,dynamic>> doc) async {
    final c=TextEditingController(); final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Schedule home collection'),content:TextField(controller:c,decoration:const InputDecoration(labelText:'Date and time')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Save'))]));
    if(ok==true&&c.text.trim().isNotEmpty) await doc.reference.update({'status':'Collection Scheduled','collectionSlot':c.text.trim(),'updatedAt':FieldValue.serverTimestamp()});
  }
  Future<void> _report(BuildContext context,QueryDocumentSnapshot<Map<String,dynamic>> doc) async {
    final c=TextEditingController(); final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Diagnostic report'),content:TextField(controller:c,maxLines:5,decoration:const InputDecoration(labelText:'Enter report / result details')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Publish'))]));
    if(ok==true&&c.text.trim().isNotEmpty){final d=doc.data(); await FirebaseFirestore.instance.collection('diagnosticResults').doc(doc.id).set({'requestId':doc.id,'patientUid':d['patientUid'],'centerUid':FirebaseAuth.instance.currentUser!.uid,'centerName':d['centerName'],'testName':d['testName'],'resultText':c.text.trim(),'createdAt':FieldValue.serverTimestamp()}); await doc.reference.update({'status':'Report Ready','updatedAt':FieldValue.serverTimestamp()});}
  }
}

class PatientDiagnosticCentersPage extends StatelessWidget {
  const PatientDiagnosticCentersPage({super.key});
  @override
  Widget build(BuildContext context)=>Scaffold(body:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:FirebaseFirestore.instance.collection('diagnosticCenters').where('active',isEqualTo:true).snapshots(),builder:(context,s){
    if(s.hasError)return Center(child:Text('Unable to load centers: ${s.error}'));
    if(!s.hasData)return const Center(child:CircularProgressIndicator());
    if(s.data!.docs.isEmpty)return const Center(child:Text('No diagnostic centers are registered yet.'));
    return ListView(padding:const EdgeInsets.all(16),children:[for(final center in s.data!.docs) _CenterListing(doc:center)]);
  }));
}

class _CenterListing extends StatelessWidget {
  const _CenterListing({required this.doc}); final QueryDocumentSnapshot<Map<String,dynamic>> doc;
  @override Widget build(BuildContext context){final d=doc.data();final tests=List<String>.from(d['tests']??[]);return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    if('${d['photoUrl']??''}'.startsWith('http'))ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.network('${d['photoUrl']}',height:130,width:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox.shrink())),
    Text('${d['centerName']}',style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)),Text('${d['address']??''}'),Text('Contact: ${d['phone']??''}'),Text('Timings: ${d['hours']??''}'),Text('Tests: ${tests.join(', ')}'),if('${d['prices']??''}'.isNotEmpty)Text('Prices: ${d['prices']}'),
    FilledButton(onPressed:()=>_request(context,d,tests),child:const Text('Request a test')),
  ])));}
  Future<void> _request(BuildContext context,Map<String,dynamic>d,List<String>tests)async{
    if(FirebaseAuth.instance.currentUser==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Please sign in first.')));return;}
    String selected=tests.isEmpty?'General test':tests.first;bool home=false;final prescription=TextEditingController();final prescriptionUrlController=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,set)=>AlertDialog(title:const Text('Request diagnostic test'),content:Column(mainAxisSize:MainAxisSize.min,children:[if(tests.isNotEmpty)DropdownButtonFormField<String>(value:selected,items:tests.map((t)=>DropdownMenuItem(value:t,child:Text(t))).toList(),onChanged:(v)=>set(()=>selected=v??selected)),TextField(controller:prescription,decoration:const InputDecoration(labelText:'Prescription details / notes')),TextField(controller:prescriptionUrlController,decoration:const InputDecoration(labelText:'Prescription image URL (optional)')), CheckboxListTile(value:home,onChanged:(v)=>set(()=>home=v??false),title:const Text('Home sample collection'))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Send request'))])));
    if(ok!=true)return;final user=FirebaseAuth.instance.currentUser!;final profile=await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    final prescriptionUrl=prescriptionUrlController.text.trim();
    await FirebaseFirestore.instance.collection('diagnosticRequests').add({'patientUid':user.uid,'patientName':profile.data()?['name']??user.displayName??'Patient','patientEmail':user.email,'centerUid':d['ownerUid'],'centerName':d['centerName'],'testName':selected,'prescriptionNotes':prescription.text.trim(),'prescriptionUrl':prescriptionUrl,'homeCollection':home,'status':'Pending','createdAt':FieldValue.serverTimestamp()});
    if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Test request sent.')));
  }
}

class PatientDiagnosticResultsPage extends StatelessWidget {
  const PatientDiagnosticResultsPage({super.key});
  @override Widget build(BuildContext context){final uid=FirebaseAuth.instance.currentUser?.uid; if(uid==null)return const Center(child:Text('Sign in to view results.'));return StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:FirebaseFirestore.instance.collection('diagnosticResults').where('patientUid',isEqualTo:uid).snapshots(),builder:(context,s){if(s.hasError)return Center(child:Text('Unable to load results: ${s.error}'));if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.docs.isEmpty)return const Center(child:Text('No diagnostic results yet.'));return ListView(padding:const EdgeInsets.all(16),children:[for(final doc in s.data!.docs)Card(child:ListTile(title:Text('${doc.data()['testName']??'Test'}'),subtitle:Text('${doc.data()['centerName']??''}\n${doc.data()['resultText']??''}'),isThreeLine:true,trailing:IconButton(tooltip:'Download PDF',icon:const Icon(Icons.download),onPressed:()=>_download(context,doc.data()))))]);});}
  Future<void> _download(BuildContext context,Map<String,dynamic>d)async{final pdf=pw.Document();pdf.addPage(pw.Page(build:(_)=>pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[pw.Text('Diagnostic Result',style:pw.TextStyle(fontSize:22,fontWeight:pw.FontWeight.bold)),pw.SizedBox(height:16),pw.Text('Center: ${d['centerName']??''}'),pw.Text('Test: ${d['testName']??''}'),pw.SizedBox(height:16),pw.Text('${d['resultText']??''}')])));final bytes=Uint8List.fromList(await pdf.save());if(kIsWeb){final ok=await downloadPdf(bytes,'diagnostic_result.pdf');if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(ok?'PDF downloaded.':'PDF download failed.')));}else{await Printing.sharePdf(bytes:bytes,filename:'diagnostic_result.pdf');}}
}

Future<void> _openUrl(BuildContext context,String url)async{final uri=Uri.tryParse(url);if(uri!=null)await launchUrl(uri,mode:LaunchMode.externalApplication);}
