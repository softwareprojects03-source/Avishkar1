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

class DiagnosticCenterDashboard extends StatelessWidget {
  const DiagnosticCenterDashboard({super.key});
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Scaffold(body: Center(child: Text('Please sign in again.')));
    final db = FirebaseFirestore.instance;
    return Scaffold(appBar:AppBar(title:const Text('Diagnostic Center Dashboard'),actions:[IconButton(onPressed:()async{await FirebaseAuth.instance.signOut(); if(context.mounted) Navigator.pushAndRemoveUntil(context,MaterialPageRoute(builder:(_)=>const DiagnosticCenterAccessPage()),(_)=>false);},icon:const Icon(Icons.logout))]),
      body:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:db.collection('diagnosticRequests').where('centerUid',isEqualTo:uid).snapshots(),builder:(context,snapshot){
        if(snapshot.hasError)return Center(child:Text('Could not load requests: ${snapshot.error}'));
        if(!snapshot.hasData)return const Center(child:CircularProgressIndicator());
        final docs=snapshot.data!.docs..sort((a,b)=>((b.data()['createdAt'] as Timestamp?)?.millisecondsSinceEpoch??0).compareTo((a.data()['createdAt'] as Timestamp?)?.millisecondsSinceEpoch??0));
        return ListView(padding:const EdgeInsets.all(16),children:[
          Text('Incoming requests: ${docs.length}',style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
          for(final doc in docs) _CenterRequestCard(doc:doc),
        ]);
      }),
    );
  }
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
