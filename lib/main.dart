import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CciWellspringsApp());
}

class CciWellspringsApp extends StatelessWidget {
  const CciWellspringsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CCI WELLSPRINGS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00695C), // Deep Teal
          primary: const Color(0xFF00695C),
          secondary: const Color(0xFF00897B),
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5F7F6),
        fontFamily: 'Roboto',
      ),
      home: const RecordListScreen(),
    );
  }
}

// ==========================================
// DATA MODEL
// ==========================================
class Member {
  final int? id;
  final String name;
  final String phone;
  final String role;

  Member({this.id, required this.name, required this.phone, required this.role});

  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'phone': phone, 'role': role};

  factory Member.fromMap(Map<String, dynamic> map) {
    return Member(
      id: map['id'],
      name: map['name'],
      phone: map['phone'],
      role: map['role'],
    );
  }
}

// ==========================================
// DATABASE HELPER (SQLite)
// ==========================================
class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('cci_wellsprings_v2.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);
    return await openDatabase(path, version: 1, onCreate: _createDB);
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE members (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL,
        role TEXT NOT NULL
      )
    ''');
  }

  Future<int> create(Member member) async {
    final db = await instance.database;
    return await db.insert('members', member.toMap());
  }

  Future<List<Member>> readAllMembers([String? searchQuery]) async {
    final db = await instance.database;
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final maps = await db.query('members', where: 'name LIKE ?', whereArgs: ['%$searchQuery%'], orderBy: 'name ASC');
      return maps.map((map) => Member.fromMap(map)).toList();
    } else {
      final maps = await db.query('members', orderBy: 'name ASC');
      return maps.map((map) => Member.fromMap(map)).toList();
    }
  }

  Future<int> update(Member member) async {
    final db = await instance.database;
    return db.update('members', member.toMap(), where: 'id = ?', whereArgs: [member.id]);
  }

  Future<int> delete(int id) async {
    final db = await instance.database;
    return await db.delete('members', where: 'id = ?', whereArgs: [id]);
  }
}

// ==========================================
// MODERN USER INTERFACE
// ==========================================
class RecordListScreen extends StatefulWidget {
  const RecordListScreen({super.key});

  @override
  State<RecordListScreen> createState() => _RecordListScreenState();
}

class _RecordListScreenState extends State<RecordListScreen> {
  List<Member> members = [];
  bool isLoading = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    refreshMembers();
  }

  Future refreshMembers([String? query]) async {
    setState(() => isLoading = true);
    members = await DatabaseHelper.instance.readAllMembers(query);
    setState(() => isLoading = false);
  }

  // Modern Bottom Sheet for Add/Edit
  void _showBottomForm([Member? existingMember]) {
    final nameController = TextEditingController(text: existingMember?.name ?? '');
    final phoneController = TextEditingController(text: existingMember?.phone ?? '');
    final roleController = TextEditingController(text: existingMember?.role ?? '');
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 24,
          right: 24,
          top: 24,
        ),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                existingMember == null ? 'New Record' : 'Edit Record',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF00695C)),
              ),
              const SizedBox(height: 20),
              _buildTextField(nameController, 'Full Name', Icons.person_outline),
              const SizedBox(height: 16),
              _buildTextField(phoneController, 'Phone Number', Icons.phone_outlined, isPhone: true),
              const SizedBox(height: 16),
              _buildTextField(roleController, 'Role / Department', Icons.badge_outlined),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00695C),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 2,
                  ),
                  onPressed: () async {
                    if (formKey.currentState!.validate()) {
                      final member = Member(
                        id: existingMember?.id,
                        name: nameController.text.trim(),
                        phone: phoneController.text.trim(),
                        role: roleController.text.trim(),
                      );
                      if (existingMember == null) {
                        await DatabaseHelper.instance.create(member);
                      } else {
                        await DatabaseHelper.instance.update(member);
                      }
                      if (context.mounted) Navigator.pop(context);
                      refreshMembers(_searchController.text);
                    }
                  },
                  child: const Text('Save Record', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, IconData icon, {bool isPhone = false}) {
    return TextFormField(
      controller: controller,
      keyboardType: isPhone ? TextInputType.phone : TextInputType.text,
      validator: (value) => value!.isEmpty ? 'This field is required' : null,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.grey.shade600),
        filled: true,
        fillColor: Colors.grey.shade100,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF00695C), width: 2),
        ),
      ),
    );
  }

  void _confirmDelete(int id) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Record?'),
        content: const Text('This action cannot be undone. Are you sure?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade50, elevation: 0),
            onPressed: () async {
              await DatabaseHelper.instance.delete(id);
              if (context.mounted) Navigator.pop(context);
              refreshMembers(_searchController.text);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Modern Sticky Header
          SliverAppBar(
            expandedHeight: 160.0,
            floating: false,
            pinned: true,
            backgroundColor: const Color(0xFF00695C),
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
              title: const Text(
                'CCI WELLSPRINGS',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, letterSpacing: 1.0, color: Colors.white),
              ),
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF004D40), Color(0xFF00897B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: const Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: EdgeInsets.only(right: 20.0, top: 20.0),
                    child: Icon(Icons.church_outlined, size: 80, color: Colors.white24),
                  ),
                ),
              ),
            ),
          ),

          // Search Bar Section
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: TextField(
                controller: _searchController,
                onChanged: refreshMembers,
                decoration: InputDecoration(
                  hintText: 'Search members...',
                  prefixIcon: const Icon(Icons.search, color: Colors.grey),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                ),
              ),
            ),
          ),

          // Content List
          if (isLoading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
          else if (members.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.folder_open_outlined, size: 80, color: Colors.grey.shade400),
                    const SizedBox(height: 16),
                    Text('No records found.', style: TextStyle(color: Colors.grey.shade600, fontSize: 18, fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final member = members[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4)),
                        ],
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        leading: Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0F2F1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text(
                              member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                              style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF00695C), fontSize: 20),
                            ),
                          ),
                        ),
                        title: Text(member.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        subtitle: Padding(
                          padding: const EdgeInsets.top(6.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                const Icon(Icons.phone_outlined, size: 14, color: Colors.grey),
                                const SizedBox(width: 6),
                                Text(member.phone, style: TextStyle(color: Colors.grey.shade700))
                              ]),
                              const SizedBox(height: 4),
                              Row(children: [
                                const Icon(Icons.badge_outlined, size: 14, color: Color(0xFF00897B)),
                                const SizedBox(width: 6),
                                Text(member.role, style: const TextStyle(color: Color(0xFF00897B), fontWeight: FontWeight.w500))
                              ]),
                            ],
                          ),
                        ),
                        trailing: PopupMenuButton<String>(
                          icon: Icon(Icons.more_vert, color: Colors.grey.shade600),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          onSelected: (value) {
                            if (value == 'edit') _showBottomForm(member);
                            if (value == 'delete') _confirmDelete(member.id!);
                          },
                          itemBuilder: (context) => [
                            const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit_outlined, size: 20, color: Colors.blue), SizedBox(width: 12), Text('Edit')])),
                            const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete_outline, size: 20, color: Colors.red), SizedBox(width: 12), Text('Delete')])),
                          ],
                        ),
                      ),
                    );
                  },
                  childCount: members.length,
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF00695C),
        foregroundColor: Colors.white,
        elevation: 4,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Member', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5)),
        onPressed: () => _showBottomForm(),
      ),
    );
  }
}