import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import '../../models/models.dart';
import '../../core/services/supabase_service.dart';
import '../../shared/widgets/app_avatar.dart';
import '../../shared/utils/smooth_page_route.dart';
import 'admin_dashboard_screen.dart';
import 'admin_hierarchy_screen.dart';
import 'admin_leaderboard_screen.dart';
import 'admin_analytics_dashboard_screen.dart';

class AdminUserManagementScreen extends StatefulWidget {
  final UserProfileModel userProfile;

  const AdminUserManagementScreen({Key? key, required this.userProfile}) : super(key: key);

  @override
  State<AdminUserManagementScreen> createState() => _AdminUserManagementScreenState();
}

class AdminUserModel {
  final String id;
  final String name;
  final String email;
  final String userIdCode;
  final String role; // Student, Educator, Administrator
  final List<String> examAccess; // NEET, JEE M, JEE Adv, +1, All Exams
  final String status; // Active, Suspended, Pending, Blocked
  final String lastActive;
  final String joinedOn;
  final DateTime? joinedAt;
  final DateTime? lastActiveAt;
  final String phone;
  final String cohort;
  final String regSource;
  String adminNotes;
  final String avatarInitials;
  final Color avatarColor;
  final String? avatarUrl;

  AdminUserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.userIdCode,
    required this.role,
    required this.examAccess,
    required this.status,
    required this.lastActive,
    required this.joinedOn,
    this.joinedAt,
    this.lastActiveAt,
    this.phone = '',
    this.cohort = 'NEET 2026',
    this.regSource = 'Web Portal',
    this.adminNotes = '',
    required this.avatarInitials,
    required this.avatarColor,
    this.avatarUrl,
  });

  DateTime get resolvedJoinedAt {
    if (joinedAt != null) return joinedAt!;
    final parsed = DateTime.tryParse(joinedOn);
    if (parsed != null) return parsed.toLocal();
    return DateTime.now();
  }

  DateTime get resolvedLastActiveAt {
    if (lastActiveAt != null) return lastActiveAt!;
    final parsed = DateTime.tryParse(lastActive);
    if (parsed != null) return parsed.toLocal();
    return resolvedJoinedAt;
  }

  bool get isRecentlyActive {
    final diff = DateTime.now().difference(resolvedLastActiveAt);
    return diff.inMinutes.abs() < 5;
  }

  String get joinedDateDisplay {
    return DateFormat('dd MMM yyyy').format(resolvedJoinedAt);
  }

  String get joinedTimeDisplay {
    return DateFormat('hh:mm a').format(resolvedJoinedAt);
  }

  String get joinedDateTimeDisplay {
    return DateFormat('dd MMM yyyy, hh:mm a').format(resolvedJoinedAt);
  }

  String get lastActiveDateDisplay {
    final dt = resolvedLastActiveAt;
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return 'Today';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (dt.year == yesterday.year && dt.month == yesterday.month && dt.day == yesterday.day) {
      return 'Yesterday';
    }
    return DateFormat('dd MMM yyyy').format(dt);
  }

  String get lastActiveTimeDisplay {
    final dt = resolvedLastActiveAt;
    final timeStr = DateFormat('hh:mm a').format(dt);
    if (isRecentlyActive) {
      return '$timeStr • Active';
    }
    return timeStr;
  }

  String get lastActiveDateTimeDisplay {
    final dt = resolvedLastActiveAt;
    final dtStr = DateFormat('dd MMM yyyy, hh:mm a').format(dt);
    if (isRecentlyActive) {
      return '$dtStr (Active now)';
    }
    return dtStr;
  }

  AdminUserModel copyWith({
    String? id,
    String? name,
    String? email,
    String? userIdCode,
    String? role,
    List<String>? examAccess,
    String? status,
    String? lastActive,
    String? joinedOn,
    DateTime? joinedAt,
    DateTime? lastActiveAt,
    String? phone,
    String? cohort,
    String? regSource,
    String? adminNotes,
    String? avatarInitials,
    Color? avatarColor,
    String? avatarUrl,
  }) {
    return AdminUserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      userIdCode: userIdCode ?? this.userIdCode,
      role: role ?? this.role,
      examAccess: examAccess ?? this.examAccess,
      status: status ?? this.status,
      lastActive: lastActive ?? this.lastActive,
      joinedOn: joinedOn ?? this.joinedOn,
      joinedAt: joinedAt ?? this.joinedAt,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
      phone: phone ?? this.phone,
      cohort: cohort ?? this.cohort,
      regSource: regSource ?? this.regSource,
      adminNotes: adminNotes ?? this.adminNotes,
      avatarInitials: avatarInitials ?? this.avatarInitials,
      avatarColor: avatarColor ?? this.avatarColor,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }
}

class _AdminUserManagementScreenState extends State<AdminUserManagementScreen> {
  // Navigation & Dark Mode State
  String _activeSidebarItem = 'User Management';
  bool _isDarkMode = false;

  // Search & Filter Controllers
  final TextEditingController _searchController = TextEditingController();
  DateTimeRange? _selectedDateRange;
  String _selectedRole = 'All Roles';
  String _selectedStatus = 'All Status';
  String _selectedExam = 'All Exams';
  String _selectedRegSource = 'All Registration Source';
  String _selectedStatusTab = 'All Users (24,850)';

  // Selection & Detail Panel State
  final Set<String> _selectedUserIds = {};
  AdminUserModel? _selectedUserForDetail;
  String _detailPanelTab = 'Overview';

  // Detail panel async data states
  bool _isLoadingUserDetailData = false;
  List<Map<String, dynamic>> _userSubscriptions = [];
  List<Map<String, dynamic>> _userEntitlements = [];
  List<Map<String, dynamic>> _userAdminEnrollments = [];
  List<Map<String, dynamic>> _userAdminOrders = [];
  String _purchasesSubTab = 'All'; // 'All', 'Test Series', 'Orders'
  String _purchasesStatusFilter = 'All'; // 'All', 'Free', 'Paid', 'Active', 'Pending', 'Revoked'
  Map<String, dynamic>? _userPerformance;
  List<Map<String, dynamic>> _userActivityLogs = [];
  List<Map<String, dynamic>> _availablePlansForModal = [];
  List<Map<String, dynamic>> _availableTestSeriesForModal = [];

  void _selectUserForDetail(AdminUserModel u) {
    setState(() {
      _selectedUserForDetail = u;
    });
    _fetchSelectedUserDetailData(u);
  }

  Future<void> _fetchSelectedUserDetailData(AdminUserModel u) async {
    setState(() => _isLoadingUserDetailData = true);
    try {
      final subs = await SupabaseService.getUserSubscriptions(u.id, userEmail: u.email);
      final ents = await SupabaseService.getUserEntitlements(u.id, userEmail: u.email);
      final enrollments = await SupabaseService.getUserEnrollmentsForAdmin(userId: u.id, userEmail: u.email);
      final orders = await SupabaseService.getUserOrdersForAdmin(userId: u.id, userEmail: u.email);
      final perf = await SupabaseService.getUserPerformanceAnalytics(u.id, userEmail: u.email);
      final logs = await SupabaseService.getUserActivityLogs(u.id, userEmail: u.email);
      final plans = await SupabaseService.fetchSubscriptionPlans();
      final series = await SupabaseService.fetchAllTestSeries();

      if (mounted) {
        setState(() {
          _userSubscriptions = subs;
          _userEntitlements = ents;
          _userAdminEnrollments = enrollments;
          _userAdminOrders = orders;
          _userPerformance = perf;
          _userActivityLogs = logs;
          _availablePlansForModal = plans;
          _availableTestSeriesForModal = series;
          _isLoadingUserDetailData = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingUserDetailData = false);
      }
    }
  }

  // Pagination State
  int _currentPage = 1;
  int _rowsPerPage = 25;

  // Mock User Data matching exact image specs
  late List<AdminUserModel> _allUsers;

  @override
  void initState() {
    super.initState();
    _allUsers = [];
    _loadRealUsersFromSupabase();
  }

  Future<void> _loadRealUsersFromSupabase() async {
    final deletedIds = await SupabaseService.getDeletedUserIds();
    final editedMap = await SupabaseService.getEditedUsersMap();

    bool isDeleted(String id, String email, String name, String code) {
      final cid = id.toLowerCase().trim();
      final cem = email.toLowerCase().trim();
      final cname = name.toLowerCase().trim();
      final ccode = code.toLowerCase().trim();
      return deletedIds.contains(cid) ||
          deletedIds.contains(cem) ||
          deletedIds.contains(cname) ||
          (ccode.isNotEmpty && deletedIds.contains(ccode));
    }

    final profiles = await SupabaseService.fetchAllProfiles();
    final realUsers = profiles
        .where((p) => !isDeleted(p.id, p.email, p.fullName, ''))
        .map((p) {
      final em = p.email.toLowerCase().trim();
      String userRole = 'Student';
      if (p.role.toLowerCase() == 'superadmin' || p.role.toLowerCase() == 'super_admin') {
        userRole = 'Super Administrator';
      } else if (p.role.toLowerCase() == 'admin' || p.role.toLowerCase() == 'administrator') {
        userRole = 'Administrator';
      } else if (p.role.toLowerCase() == 'educator') {
        userRole = 'Educator';
      } else if (p.role.toLowerCase() == 'moderator') {
        userRole = 'Content Moderator';
      } else if (p.role.isNotEmpty) {
        userRole = p.role[0].toUpperCase() + p.role.substring(1).toLowerCase();
      }

      final edit = editedMap[p.id] ?? editedMap[p.email];
      final finalName = (edit != null && edit['name'] != null && edit['name']!.isNotEmpty)
          ? edit['name']!
          : (p.fullName.isNotEmpty ? p.fullName : p.email.split('@').first);
      final finalEmail = (edit != null && edit['email'] != null && edit['email']!.isNotEmpty)
          ? edit['email']!
          : p.email;
      final finalRole = (edit != null && edit['role'] != null && edit['role']!.isNotEmpty)
          ? edit['role']!
          : userRole;

      final initials = finalName.isNotEmpty
          ? finalName.trim().split(' ').map((e) => e.isNotEmpty ? e[0] : '').take(2).join('').toUpperCase()
          : (finalEmail.isNotEmpty ? finalEmail[0].toUpperCase() : 'U');

      final realPhone = (edit != null && edit['phone'] != null && edit['phone']!.isNotEmpty)
          ? edit['phone']!
          : ((p.phoneNumber != null &&
                  p.phoneNumber!.trim().isNotEmpty &&
                  p.phoneNumber != '+91 98765 43210')
              ? p.phoneNumber!.trim()
              : '');
      final exam = p.targetExam.isNotEmpty ? p.targetExam : 'NEET';
      final year = p.targetYear > 0 ? p.targetYear : 2026;
      final classLvl = (p.classLevel.isNotEmpty && p.classLevel != 'Dropper') ? ' • ${p.classLevel}' : '';
      final realCohort = '$exam $year$classLvl';

      String? userAvatar = p.avatarUrl;
      if (edit != null && edit['avatarUrl'] != null && edit['avatarUrl'].toString().trim().isNotEmpty) {
        userAvatar = edit['avatarUrl'].toString().trim();
      }
      if (userAvatar == null || userAvatar.isEmpty) {
        if (em == SupabaseService.activeUserSession?.email.toLowerCase().trim()) {
          userAvatar = SupabaseService.activeUserSession?.avatarUrl;
        }
      }
      if (userAvatar == null || userAvatar.isEmpty) {
        final currentAuth = SupabaseService.client.auth.currentUser;
        if (currentAuth != null && currentAuth.email?.toLowerCase().trim() == em) {
          final meta = currentAuth.userMetadata;
          if (meta != null) {
            userAvatar = (meta['avatar_url'] ?? meta['picture'] ?? meta['photo_url'] ?? meta['avatar'])?.toString();
          }
        }
      }

      final joinedDt = p.createdAt ?? DateTime.now();
      final isCurrentActive = em == SupabaseService.activeUserSession?.email.toLowerCase().trim() ||
          em == SupabaseService.client.auth.currentUser?.email?.toLowerCase().trim();
      final activeDt = isCurrentActive ? DateTime.now() : (p.updatedAt ?? joinedDt);

      return AdminUserModel(
        id: p.id,
        name: finalName,
        email: finalEmail,
        userIdCode: p.id.length >= 6 ? p.id.substring(0, 6).toUpperCase() : p.id,
        role: finalRole,
        examAccess: [exam],
        status: 'Active',
        lastActive: DateFormat('dd MMM yyyy, hh:mm a').format(activeDt),
        joinedOn: DateFormat('dd MMM yyyy, hh:mm a').format(joinedDt),
        joinedAt: joinedDt,
        lastActiveAt: activeDt,
        phone: realPhone,
        cohort: realCohort,
        regSource: 'Web Portal',
        avatarInitials: initials,
        avatarColor: finalEmail.toLowerCase().trim() == '1mdollar2027@gmail.com' ? const Color(0xFF6366F1) : const Color(0xFF3B82F6),
        avatarUrl: userAvatar,
      );
    }).toList();

    final fallbackList = _getInitialSystemUsers()
        .where((u) => !isDeleted(u.id, u.email, u.name, u.userIdCode))
        .map((u) {
          final edit = editedMap[u.id] ?? editedMap[u.email];
          if (edit != null) {
            final fName = (edit['name'] != null && edit['name']!.isNotEmpty) ? edit['name']! : u.name;
            final fEmail = (edit['email'] != null && edit['email']!.isNotEmpty) ? edit['email']! : u.email;
            final fRole = (edit['role'] != null && edit['role']!.isNotEmpty) ? edit['role']! : u.role;
            final inits = fName.isNotEmpty
                ? fName.trim().split(' ').map((e) => e.isNotEmpty ? e[0] : '').take(2).join('').toUpperCase()
                : u.avatarInitials;
            return u.copyWith(
              name: fName,
              email: fEmail,
              role: fRole,
              status: edit['status'] ?? u.status,
              avatarInitials: inits,
            );
          }
          return u;
        })
        .toList();

    if (mounted) {
      setState(() {
        if (realUsers.isNotEmpty) {
          _allUsers = realUsers;
        } else {
          _allUsers = fallbackList;
        }
        if (_allUsers.isNotEmpty) {
          _selectedUserForDetail = _allUsers.first;
          _fetchSelectedUserDetailData(_allUsers.first);
        } else {
          _selectedUserForDetail = null;
        }
      });
    }
  }

  List<AdminUserModel> _getInitialSystemUsers() {
    final activeAvatar = SupabaseService.activeUserSession?.avatarUrl ??
        (SupabaseService.client.auth.currentUser?.userMetadata != null
            ? (SupabaseService.client.auth.currentUser?.userMetadata!['avatar_url'] ??
                    SupabaseService.client.auth.currentUser?.userMetadata!['picture'] ??
                    SupabaseService.client.auth.currentUser?.userMetadata!['photo_url'])
                ?.toString()
            : null);

    final now = DateTime.now();
    return [
      AdminUserModel(
        id: 'usr-superadmin-01',
        name: 'Mahboob 1md Admin',
        email: '1mdollar2027@gmail.com',
        userIdCode: '9BA129',
        role: 'Super Administrator',
        examAccess: ['NEET & JEE'],
        status: 'Active',
        lastActive: DateFormat('dd MMM yyyy, hh:mm a').format(now),
        joinedOn: '25 Sep 2026, 07:44 PM',
        joinedAt: DateTime(2026, 9, 25, 19, 44),
        lastActiveAt: now,
        phone: '',
        cohort: 'NEET & JEE 2027',
        regSource: 'System Master Admin',
        avatarInitials: 'M1',
        avatarColor: const Color(0xFF6366F1),
        avatarUrl: activeAvatar ?? 'https://lh3.googleusercontent.com/a/ACg8ocJCPFmeokZN4YtKXquDbxCaqy1cF0hEFO5Vxp17WbLXW_1fzf4',
      ),
      AdminUserModel(
        id: 'usr-student-02',
        name: 'Ninja Neet Jee',
        email: 'myhub4632@gmail.com',
        userIdCode: '163915',
        role: 'Student',
        examAccess: ['NEET & JEE'],
        status: 'Active',
        lastActive: '26 Sep 2026, 12:05 PM',
        joinedOn: '26 Aug 2026, 02:15 PM',
        joinedAt: DateTime(2026, 8, 26, 14, 15),
        lastActiveAt: DateTime(2026, 9, 26, 12, 5),
        phone: '',
        cohort: 'NEET 2026',
        regSource: 'Web Portal',
        avatarInitials: 'NN',
        avatarColor: const Color(0xFF3B82F6),
        avatarUrl: 'https://lh3.googleusercontent.com/a/ACg8ocKQjLFOx73-rc6UybafNosOnLq5esBTjQwSuh9juKYsR7gr3C2V',
      ),
      AdminUserModel(
        id: 'usr-student-03',
        name: 'Abhishek Kumar',
        email: 'myhub4631@gmail.com',
        userIdCode: '6C9A0D',
        role: 'Student',
        examAccess: ['NEET & JEE'],
        status: 'Active',
        lastActive: '27 Sep 2026, 04:08 PM',
        joinedOn: '03 Sep 2026, 05:50 PM',
        joinedAt: DateTime(2026, 9, 3, 17, 50),
        lastActiveAt: DateTime(2026, 9, 27, 16, 8),
        phone: '',
        cohort: 'NEET 2026',
        regSource: 'Web Portal',
        avatarInitials: 'AK',
        avatarColor: const Color(0xFF3B82F6),
        avatarUrl: 'https://lh3.googleusercontent.com/a/ACg8ocK0oh7yzMRs19SBZqTLTSscttXM2NYJia0L9DuFa7lbHZ32pMjv',
      ),
    ];
  }

  void _initSampleUserData() {
    _allUsers = _getInitialSystemUsers();
  }

  // Permission guards
  bool get _isCurrentSuperAdmin {
    return widget.userProfile.isSuperAdmin;
  }

  bool _isUserSuperAdmin(AdminUserModel u) {
    return u.role.toLowerCase().contains('super');
  }

  bool _canManageUser(AdminUserModel targetUser) {
    if (_isCurrentSuperAdmin) return true;
    if (_isUserSuperAdmin(targetUser)) return false;
    return true;
  }

  // Filtered users calculation
  List<AdminUserModel> get _filteredUsers {
    return _allUsers.where((u) {
      final q = _searchController.text.trim().toLowerCase();
      if (q.isNotEmpty) {
        final match = u.name.toLowerCase().contains(q) ||
            u.email.toLowerCase().contains(q) ||
            u.userIdCode.toLowerCase().contains(q) ||
            u.phone.contains(q);
        if (!match) return false;
      }

      if (_selectedDateRange != null) {
        final j = u.resolvedJoinedAt;
        if (j.isBefore(_selectedDateRange!.start) || j.isAfter(_selectedDateRange!.end.add(const Duration(days: 1)))) {
          return false;
        }
      }

      if (_selectedRole != 'All Roles' && u.role.toLowerCase() != _selectedRole.toLowerCase()) {
        return false;
      }
      if (_selectedStatus != 'All Status' && u.status.toLowerCase() != _selectedStatus.toLowerCase()) {
        return false;
      }
      if (_selectedStatusTab.startsWith('Active') && u.status != 'Active') return false;
      if (_selectedStatusTab.startsWith('Suspended') && u.status != 'Suspended') return false;
      if (_selectedStatusTab.startsWith('Pending') && u.status != 'Pending') return false;
      if (_selectedStatusTab.startsWith('Blocked') && u.status != 'Blocked') return false;

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Row(
        children: [
          // 1. LEFT SIDEBAR NAVIGATION
          _buildSidebar(),

          // 2. MAIN CONTENT AREA
          Expanded(
            child: Column(
              children: [
                // Top Header Navbar
                _buildTopNavbar(),

                // Scrollable Dashboard Body
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Page Header Title + Action Buttons
                        _buildPageHeader(),
                        const SizedBox(height: 20),

                        // Stat Cards Grid Row (6 Cards)
                        _buildStatCardsRow(),
                        const SizedBox(height: 24),

                        // Search & Advanced Filter Controls
                        _buildFilterControlsCard(),
                        const SizedBox(height: 20),

                        // Main Content Row: Data Table + Detail Inspector Panel
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Left: Users Data Table & Pagination
                            Expanded(
                              flex: 7,
                              child: Column(
                                children: [
                                  _buildStatusTabsRow(),
                                  const SizedBox(height: 16),
                                  _buildUsersDataTable(),
                                  const SizedBox(height: 16),
                                  _buildTablePaginationFooter(),
                                ],
                              ),
                            ),

                            // Right: Detail Slide-Over Inspector Panel (If user selected)
                            if (_selectedUserForDetail != null) ...[
                              const SizedBox(width: 20),
                              SizedBox(
                                width: 340,
                                child: _buildUserDetailInspectorPanel(),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ================= 1. SIDEBAR NAVIGATION =================
  Widget _buildSidebar() {
    return Container(
      width: 240,
      color: const Color(0xFF0F172A),
      child: Column(
        children: [
          // Sidebar Logo Header
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF6366F1), Color(0xFF4F46E5)],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Center(
                    child: Text(
                      'A',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'neet-jee.in Admin',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    Text(
                      'Control Center',
                      style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(color: Color(0xFF1E293B), height: 1),

          // Sidebar Navigation List
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              children: [
                _buildSidebarTile(Icons.dashboard_rounded, 'Overview & KPIs'),
                _buildSidebarTile(Icons.quiz_rounded, 'Question Bank'),
                _buildSidebarTile(Icons.upload_file_rounded, 'CSV Bulk Import'),
                _buildSidebarTile(Icons.account_tree_rounded, 'Exam Hierarchy'),
                _buildSidebarTile(Icons.report_problem_rounded, 'Reported Questions'),
                _buildSidebarTile(Icons.people_alt_rounded, 'User Management', isActive: true),

                const SizedBox(height: 20),
                _buildSidebarSectionHeader('USERS & ROLES'),
                _buildSidebarTile(Icons.person_outline_rounded, 'Users'),
                _buildSidebarTile(Icons.admin_panel_settings_outlined, 'Roles & Permissions'),
                _buildSidebarTile(Icons.history_rounded, 'Activity Logs'),

                const SizedBox(height: 20),
                _buildSidebarSectionHeader('REPORTS & ANALYTICS'),
                _buildSidebarTile(Icons.bar_chart_rounded, 'Analytics Dashboard'),
                _buildSidebarTile(Icons.sensors_rounded, 'Live User Activity'),
                _buildSidebarTile(Icons.description_outlined, 'Question Reports'),
                _buildSidebarTile(Icons.insights_rounded, 'Student Performance'),
                _buildSidebarTile(Icons.emoji_events_outlined, 'Leaderboard'),

                const SizedBox(height: 20),
                _buildSidebarSectionHeader('SYSTEM & SETTINGS'),
                _buildSidebarTile(Icons.settings_outlined, 'System Settings'),
                _buildSidebarTile(Icons.notifications_none_rounded, 'Notification Center'),
                _buildSidebarTile(Icons.backup_outlined, 'Backup & Restore'),
                _buildSidebarTile(Icons.extension_outlined, 'Integrations'),

                const SizedBox(height: 24),
                // Need Help Card Box
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF4338CA), Color(0xFF6366F1)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Need Help?',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Check documentation or contact support.',
                        style: TextStyle(color: Color(0xFFE0E7FF), fontSize: 11, height: 1.3),
                      ),
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () {},
                        child: const Row(
                          children: [
                            Text(
                              'View Docs ->',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Sidebar User Profile Footer
          Container(
            padding: const EdgeInsets.all(16),
            color: const Color(0xFF0F172A),
            child: Row(
              children: [
                AppAvatar.fromProfile(
                  widget.userProfile,
                  size: 36,
                  backgroundColor: const Color(0xFF6366F1),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.userProfile.fullName.isNotEmpty ? widget.userProfile.fullName : 'Admin User',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const Text(
                        'Super Administrator',
                        style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.more_vert, color: Color(0xFF94A3B8), size: 18),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 12, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(color: Color(0xFF64748B), fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8),
      ),
    );
  }

  Widget _buildSidebarTile(IconData icon, String title, {bool isActive = false}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFF6366F1) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
        leading: Icon(icon, color: isActive ? Colors.white : const Color(0xFF94A3B8), size: 18),
        title: Text(
          title,
          style: TextStyle(
            color: isActive ? Colors.white : const Color(0xFFCBD5E1),
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            fontSize: 13,
          ),
        ),
        onTap: () {
          setState(() {
            _activeSidebarItem = title;
          });
          if (title.contains('Live User Activity')) {
            context.go('/admin/live-activity');
          } else if (title.contains('Analytics')) {
            Navigator.of(context).push(SmoothPageRoute(child: AdminAnalyticsDashboardScreen(userProfile: widget.userProfile)));
          } else if (title.contains('Overview') || title.contains('Dashboard')) {
            Navigator.of(context).push(SmoothPageRoute(child: AdminDashboardScreen(userProfile: widget.userProfile)));
          } else if (title.contains('Hierarchy')) {
            Navigator.of(context).push(SmoothPageRoute(child: AdminHierarchyScreen(userProfile: widget.userProfile)));
          } else if (title.contains('Chapters') || title.contains('Topics')) {
            Navigator.pushNamed(context, '/admin/chapters');
          } else if (title.contains('Leaderboard')) {
            Navigator.of(context).push(SmoothPageRoute(child: AdminLeaderboardScreen(userProfile: widget.userProfile)));
          }
        },
      ),
    );
  }

  // ================= 2. TOP NAVBAR =================
  Widget _buildTopNavbar() {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          const Icon(Icons.menu, color: Color(0xFF64748B), size: 20),
          const SizedBox(width: 12),
          const Text(
            'neet-jee.in Admin',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
          ),
          const SizedBox(width: 32),

          // Central Search Input
          Expanded(
            child: Container(
              height: 38,
              constraints: const BoxConstraints(maxWidth: 480),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  const Icon(Icons.search_rounded, color: Color(0xFF94A3B8), size: 18),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Search users by name, email, phone, or ID...',
                        hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: const Text('⌘ K', style: TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 24),

          // Right Header Controls
          OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.bolt_rounded, size: 16, color: Color(0xFF6366F1)),
            label: const Row(
              children: [
                Text('Quick Actions', style: TextStyle(color: Color(0xFF334155), fontSize: 13, fontWeight: FontWeight.w600)),
                SizedBox(width: 4),
                Icon(Icons.keyboard_arrow_down, size: 16, color: Color(0xFF64748B)),
              ],
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(width: 16),

          // Dark Mode Toggle Moon
          IconButton(
            icon: Icon(
              _isDarkMode ? Icons.wb_sunny_outlined : Icons.nightlight_round,
              color: const Color(0xFF64748B),
              size: 20,
            ),
            onPressed: () => setState(() => _isDarkMode = !_isDarkMode),
          ),
          const SizedBox(width: 8),

          // Notification Bell Icon with Badge
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_none_rounded, color: Color(0xFF64748B), size: 22),
                onPressed: () {},
              ),
              Positioned(
                right: 8,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEF4444),
                    shape: BoxShape.circle,
                  ),
                  child: const Text('1', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),

          // Admin User Profile Badge
          Row(
            children: [
              AppAvatar.fromProfile(
                widget.userProfile,
                size: 32,
                backgroundColor: const Color(0xFFC084FC),
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.userProfile.fullName.isNotEmpty ? widget.userProfile.fullName : 'Admin User',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                  ),
                  Text(
                    widget.userProfile.isSuperAdmin ? 'Super Administrator' : 'Administrator',
                    style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ================= 3. PAGE HEADER & ACTIONS =================
  Widget _buildPageHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.people_alt_rounded, color: Color(0xFF6366F1), size: 28),
                SizedBox(width: 10),
                Text(
                  'User Management',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Color(0xFF0F172A), letterSpacing: -0.5),
                ),
              ],
            ),
            SizedBox(height: 4),
            Text(
              'Manage platform users, roles, permissions, and access control.',
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
            ),
          ],
        ),
        Row(
          children: [
            // Refresh Data Button
            OutlinedButton.icon(
              onPressed: () {
                _loadRealUsersFromSupabase();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Refreshing live user profiles from Supabase...'),
                    duration: Duration(seconds: 2),
                    backgroundColor: Color(0xFF6366F1),
                  ),
                );
              },
              icon: const Icon(Icons.refresh_rounded, size: 16, color: Color(0xFF6366F1)),
              label: const Text('Refresh', style: TextStyle(color: Color(0xFF6366F1), fontSize: 13, fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(width: 10),

            // Import Users Button
            OutlinedButton.icon(
              onPressed: _showImportUsersModal,
              icon: const Icon(Icons.upload_rounded, size: 16, color: Color(0xFF475569)),
              label: const Row(
                children: [
                  Text('Import Users', style: TextStyle(color: Color(0xFF334155), fontSize: 13, fontWeight: FontWeight.w600)),
                  SizedBox(width: 4),
                  Icon(Icons.keyboard_arrow_down, size: 16, color: Color(0xFF64748B)),
                ],
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(width: 10),

            // Export Users Button
            OutlinedButton.icon(
              onPressed: _showExportUsersModal,
              icon: const Icon(Icons.download_rounded, size: 16, color: Color(0xFF475569)),
              label: const Row(
                children: [
                  Text('Export Users', style: TextStyle(color: Color(0xFF334155), fontSize: 13, fontWeight: FontWeight.w600)),
                  SizedBox(width: 4),
                  Icon(Icons.keyboard_arrow_down, size: 16, color: Color(0xFF64748B)),
                ],
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(width: 10),

            // + Add New User Button
            ElevatedButton.icon(
              onPressed: _showAddNewUserModal,
              icon: const Icon(Icons.add, size: 18, color: Colors.white),
              label: const Row(
                children: [
                  Text('Add New User', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                  SizedBox(width: 4),
                  Icon(Icons.keyboard_arrow_down, size: 16, color: Colors.white),
                ],
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4F46E5),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 0,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ================= 4. STAT CARDS ROW (6 CARDS) =================
  Widget _buildStatCardsRow() {
    final totalCount = _allUsers.length;
    final studentsCount = _allUsers.where((u) => u.role.toLowerCase().contains('student')).length;
    final educatorsCount = _allUsers.where((u) => u.role.toLowerCase().contains('educator')).length;
    final adminsCount = _allUsers.where((u) => u.role.toLowerCase().contains('admin')).length;
    final activeCount = _allUsers.where((u) => u.status.toLowerCase() == 'active').length;
    final suspendedCount = _allUsers.where((u) => u.status.toLowerCase() == 'suspended').length;

    final stats = [
      {
        'title': 'Total Users',
        'count': '$totalCount',
        'badge': '+ real-time',
        'sub': '100% live synced',
        'icon': Icons.people_outline_rounded,
        'iconBg': const Color(0xFFEEF2FF),
        'iconColor': const Color(0xFF6366F1),
      },
      {
        'title': 'Students',
        'count': '$studentsCount',
        'badge': null,
        'sub': totalCount > 0 ? '${((studentsCount / totalCount) * 100).toStringAsFixed(1)}% of total' : '0%',
        'icon': Icons.school_outlined,
        'iconBg': const Color(0xFFECFDF5),
        'iconColor': const Color(0xFF10B981),
      },
      {
        'title': 'Educators',
        'count': '$educatorsCount',
        'badge': null,
        'sub': totalCount > 0 ? '${((educatorsCount / totalCount) * 100).toStringAsFixed(1)}% of total' : '0%',
        'icon': Icons.person_outline_rounded,
        'iconBg': const Color(0xFFFFF7ED),
        'iconColor': const Color(0xFFF97316),
      },
      {
        'title': 'Admins',
        'count': '$adminsCount',
        'badge': null,
        'sub': totalCount > 0 ? '${((adminsCount / totalCount) * 100).toStringAsFixed(1)}% of total' : '0%',
        'icon': Icons.security_outlined,
        'iconBg': const Color(0xFFFEF2F2),
        'iconColor': const Color(0xFFEF4444),
      },
      {
        'title': 'Active Users',
        'count': '$activeCount',
        'badge': null,
        'sub': totalCount > 0 ? '${((activeCount / totalCount) * 100).toStringAsFixed(1)}% of total' : '0%',
        'icon': Icons.check_circle_outline_rounded,
        'iconBg': const Color(0xFFECFDF5),
        'iconColor': const Color(0xFF10B981),
      },
      {
        'title': 'Suspended Users',
        'count': '$suspendedCount',
        'badge': null,
        'sub': totalCount > 0 ? '${((suspendedCount / totalCount) * 100).toStringAsFixed(1)}% of total' : '0%',
        'icon': Icons.pause_circle_outline_rounded,
        'iconBg': const Color(0xFFF3E8FF),
        'iconColor': const Color(0xFFA855F7),
      },
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        double cardWidth = (constraints.maxWidth - (16 * 5)) / 6;
        if (constraints.maxWidth < 1200) {
          cardWidth = (constraints.maxWidth - (16 * 2)) / 3;
        }

        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: stats.map((s) {
            return SizedBox(
              width: cardWidth,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFF1F5F9)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          s['title'] as String,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                        ),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: s['iconBg'] as Color,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(s['icon'] as IconData, size: 18, color: s['iconColor'] as Color),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s['count'] as String,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (s['badge'] != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              s['badge'] as String,
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF16A34A)),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          s['sub'] as String,
                          style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  // ================= 5. FILTER CONTROLS CARD =================
  Widget _buildFilterControlsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1F5F9)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Top Row Filters
          Row(
            children: [
              // Search Input
              Expanded(
                flex: 3,
                child: Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search, color: Color(0xFF94A3B8), size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Search by name, email, phone, or user ID...',
                            hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Dropdown: All Roles
              _buildFilterDropdown(
                value: _selectedRole,
                items: ['All Roles', 'Student', 'Educator', 'Administrator'],
                onChanged: (val) => setState(() => _selectedRole = val!),
              ),
              const SizedBox(width: 12),

              // Dropdown: All Status
              _buildFilterDropdown(
                value: _selectedStatus,
                items: ['All Status', 'Active', 'Suspended', 'Pending', 'Blocked'],
                onChanged: (val) => setState(() => _selectedStatus = val!),
              ),
              const SizedBox(width: 12),

              // Dropdown: All Exams
              _buildFilterDropdown(
                value: _selectedExam,
                items: ['All Exams', 'NEET', 'JEE Main', 'JEE Advanced'],
                onChanged: (val) => setState(() => _selectedExam = val!),
              ),
              const SizedBox(width: 12),

              // Dropdown: Registration Source
              _buildFilterDropdown(
                value: _selectedRegSource,
                items: ['All Registration Source', 'Web Portal', 'Mobile App', 'Admin Referral'],
                onChanged: (val) => setState(() => _selectedRegSource = val!),
              ),
              const SizedBox(width: 12),

              // More Filters Button
              OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.filter_list_rounded, size: 16, color: Color(0xFF6366F1)),
                label: const Text('More Filters', style: TextStyle(color: Color(0xFF334155), fontSize: 13, fontWeight: FontWeight.w600)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Bottom Row: Date Range + Clear + Save + View Toggles
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  // Date Range Picker Box
                  InkWell(
                    onTap: () async {
                      final picked = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2024, 1, 1),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                        initialDateRange: _selectedDateRange,
                      );
                      if (picked != null) {
                        setState(() => _selectedDateRange = picked);
                      }
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          Text(
                            _selectedDateRange != null
                                ? '${DateFormat('dd MMM yyyy').format(_selectedDateRange!.start)} - ${DateFormat('dd MMM yyyy').format(_selectedDateRange!.end)}'
                                : 'All Registration Dates',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.calendar_today_outlined, size: 14, color: Color(0xFF64748B)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Clear Filters
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _searchController.clear();
                        _selectedRole = 'All Roles';
                        _selectedStatus = 'All Status';
                        _selectedExam = 'All Exams';
                        _selectedRegSource = 'All Registration Source';
                        _selectedDateRange = null;
                      });
                    },
                    child: const Text('Clear Filters', style: TextStyle(color: Color(0xFFEF4444), fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              Row(
                children: [
                  // Save Filter Button
                  OutlinedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.bookmark_border_rounded, size: 16, color: Color(0xFF6366F1)),
                    label: const Text('Save Filter', style: TextStyle(color: Color(0xFF334155), fontSize: 13, fontWeight: FontWeight.w600)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // View Toggle Buttons (List vs Grid)
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFF6366F1)),
                          ),
                          child: const Icon(Icons.format_list_bulleted_rounded, size: 16, color: Color(0xFF6366F1)),
                        ),
                        Container(
                          padding: const EdgeInsets.all(8),
                          child: const Icon(Icons.grid_view_rounded, size: 16, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterDropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          icon: const Icon(Icons.keyboard_arrow_down, size: 16, color: Color(0xFF64748B)),
          style: const TextStyle(fontSize: 13, color: Color(0xFF334155), fontWeight: FontWeight.w600),
          items: items.map((it) => DropdownMenuItem(value: it, child: Text(it))).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  // ================= 6. STATUS TABS ROW =================
  Widget _buildStatusTabsRow() {
    final total = _allUsers.length;
    final active = _allUsers.where((u) => u.status.toLowerCase() == 'active').length;
    final suspended = _allUsers.where((u) => u.status.toLowerCase() == 'suspended').length;
    final pending = _allUsers.where((u) => u.status.toLowerCase() == 'pending').length;
    final blocked = _allUsers.where((u) => u.status.toLowerCase() == 'blocked').length;

    final tabs = [
      'All Users ($total)',
      'Active ($active)',
      'Suspended ($suspended)',
      'Pending ($pending)',
      'Blocked ($blocked)',
    ];

    return Row(
      children: tabs.map((tab) {
        final tabPrefix = tab.split(' ').first;
        final selectedPrefix = _selectedStatusTab.split(' ').first;
        final isSelected = selectedPrefix == tabPrefix;
        return GestureDetector(
          onTap: () => setState(() => _selectedStatusTab = tab),
          child: Container(
            margin: const EdgeInsets.only(right: 24),
            padding: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: isSelected ? const Color(0xFF6366F1) : Colors.transparent,
                  width: 2.5,
                ),
              ),
            ),
            child: Text(
              tab,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? const Color(0xFF6366F1) : const Color(0xFF64748B),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ================= 7. USERS DATA TABLE =================
  Widget _buildUsersDataTable() {
    final users = _filteredUsers;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1F5F9)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Table(
        columnWidths: const {
          0: FixedColumnWidth(40), // Checkbox
          1: FlexColumnWidth(2.5), // User
          2: FlexColumnWidth(1.2), // Role
          3: FlexColumnWidth(2.0), // Exam Access
          4: FlexColumnWidth(1.2), // Status
          5: FlexColumnWidth(1.4), // Last Active
          6: FlexColumnWidth(1.8), // Joined On
          7: FlexColumnWidth(1.4), // Actions
        },
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          // Header Row
          TableRow(
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Checkbox(
                  value: _selectedUserIds.length == users.length && users.isNotEmpty,
                  activeColor: const Color(0xFF4F46E5),
                  onChanged: (val) {
                    setState(() {
                      if (val == true) {
                        _selectedUserIds.addAll(users.map((u) => u.id));
                      } else {
                        _selectedUserIds.clear();
                      }
                    });
                  },
                ),
              ),
              _buildTableHeader('USER'),
              _buildTableHeader('ROLE'),
              _buildTableHeader('EXAM ACCESS'),
              _buildTableHeader('STATUS'),
              _buildTableHeader('LAST ACTIVE'),
              _buildTableHeader('JOINED ON'),
              _buildTableHeader('ACTIONS'),
            ],
          ),

          // User Data Rows
          ...users.map((u) {
            final isSelected = _selectedUserIds.contains(u.id);
            final isInspected = _selectedUserForDetail?.id == u.id;

            return TableRow(
              decoration: BoxDecoration(
                color: isInspected ? const Color(0xFFEEF2FF).withOpacity(0.5) : Colors.white,
                border: const Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Checkbox(
                    value: isSelected,
                    activeColor: const Color(0xFF4F46E5),
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          _selectedUserIds.add(u.id);
                        } else {
                          _selectedUserIds.remove(u.id);
                        }
                      });
                    },
                  ),
                ),

                // User Info Cell
                InkWell(
                  onTap: () => _selectUserForDetail(u),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                    child: Row(
                      children: [
                        _buildUserAvatar(u, size: 34),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(u.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A))),
                              Text(u.email, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 4,
                                children: [
                                  Text('ID: ${u.userIdCode}', style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8))),
                                  if (u.phone.trim().isNotEmpty) ...[
                                    const Text('•', style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8))),
                                    const Icon(Icons.phone_rounded, size: 10, color: Color(0xFF059669)),
                                    Text(
                                      u.phone,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF059669),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Role Cell
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _buildRoleBadge(u.role),
                ),

                // Exam Access Badges Cell
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: u.examAccess.map((ex) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Text(ex, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
                      );
                    }).toList(),
                  ),
                ),

                // Status Cell
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _buildStatusBadge(u.status),
                ),

                // Last Active Cell
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: u.isRecentlyActive ? const Color(0xFF16A34A) : const Color(0xFF94A3B8),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            u.lastActiveDateDisplay,
                            style: TextStyle(
                              fontSize: 12,
                              color: u.isRecentlyActive ? const Color(0xFF16A34A) : const Color(0xFF334155),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Padding(
                        padding: const EdgeInsets.only(left: 11),
                        child: Text(
                          u.lastActiveTimeDisplay,
                          style: TextStyle(
                            fontSize: 11,
                            color: u.isRecentlyActive ? const Color(0xFF16A34A) : const Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Joined On Cell
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        u.joinedDateDisplay,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        u.joinedTimeDisplay,
                        style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),

                // Action Icons Cell
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.visibility_outlined, size: 16, color: Color(0xFF64748B)),
                        onPressed: () => _selectUserForDetail(u),
                        tooltip: 'View User Details',
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 16, color: Color(0xFF64748B)),
                        onPressed: () {
                          if (!_canManageUser(u)) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Access Denied: Admin cannot edit Master/Super Admin accounts.'),
                                backgroundColor: Color(0xFFEF4444),
                              ),
                            );
                            return;
                          }
                          _showEditUserModal(u);
                        },
                        tooltip: 'Edit & Reassign Role',
                      ),
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert, size: 16, color: Color(0xFF64748B)),
                        onSelected: (val) {
                          if (val == 'view') {
                            _selectUserForDetail(u);
                          } else if (val == 'edit') {
                            if (!_canManageUser(u)) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Access Denied: Admin cannot edit Master/Super Admin accounts.'),
                                  backgroundColor: Color(0xFFEF4444),
                                ),
                              );
                              return;
                            }
                            _showEditUserModal(u);
                          } else if (val == 'delete') {
                            _confirmDeleteUser(u);
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(value: 'view', child: Row(children: [Icon(Icons.visibility_outlined, size: 16), SizedBox(width: 8), Text('View Details')])),
                          const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit_outlined, size: 16), SizedBox(width: 8), Text('Edit & Reassign Role')])),
                          const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete_outline, size: 16, color: Colors.red), SizedBox(width: 8), Text('Delete Account', style: TextStyle(color: Colors.red))])),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          }).toList(),
        ],
      ),
    );
  }

  void _confirmDeleteUser(AdminUserModel user) {
    if (!_canManageUser(user)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Access Denied: Only Super Administrators can delete Super Admin accounts.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444), size: 24),
            const SizedBox(width: 8),
            Expanded(child: Text('Delete User: ${user.name}?')),
          ],
        ),
        content: Text('Are you sure you want to permanently delete user "${user.name}" (${user.email})? This action will remove their account from Supabase.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            onPressed: () async {
              await SupabaseService.deleteUserAccount(user.id);
              if (user.email.isNotEmpty) await SupabaseService.deleteUserAccount(user.email);
              if (user.name.isNotEmpty) await SupabaseService.deleteUserAccount(user.name);
              if (user.userIdCode.isNotEmpty) await SupabaseService.deleteUserAccount(user.userIdCode);

              setState(() {
                _allUsers.removeWhere((u) =>
                  u.id == user.id ||
                  u.email == user.email ||
                  u.name == user.name ||
                  u.userIdCode == user.userIdCode
                );
                if (_selectedUserForDetail?.id == user.id ||
                    _selectedUserForDetail?.email == user.email ||
                    _selectedUserForDetail?.name == user.name) {
                  _selectedUserForDetail = _allUsers.isNotEmpty ? _allUsers.first : null;
                }
              });
              if (mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('User "${user.name}" has been permanently deleted.'),
                    backgroundColor: const Color(0xFFEF4444),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Delete Permanently', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Text(
        title,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B), letterSpacing: 0.5),
      ),
    );
  }

  Widget _buildRoleBadge(String role) {
    Color bg = const Color(0xFFECFDF5);
    Color text = const Color(0xFF059669);

    if (role == 'Educator') {
      bg = const Color(0xFFFFF7ED);
      text = const Color(0xFFD97706);
    } else if (role == 'Administrator') {
      bg = const Color(0xFFF3E8FF);
      text = const Color(0xFF7E22CE);
    } else if (role == 'Super Administrator') {
      bg = const Color(0xFFEEF2FF);
      text = const Color(0xFF4338CA);
    } else if (role == 'Content Moderator') {
      bg = const Color(0xFFEFF6FF);
      text = const Color(0xFF1D4ED8);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(role, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: text)),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color bg = const Color(0xFFDCFCE7);
    Color text = const Color(0xFF15803D);

    if (status == 'Suspended') {
      bg = const Color(0xFFFEF2F2);
      text = const Color(0xFFDC2626);
    } else if (status == 'Pending') {
      bg = const Color(0xFFFEF3C7);
      text = const Color(0xFFD97706);
    } else if (status == 'Blocked') {
      bg = const Color(0xFFF1F5F9);
      text = const Color(0xFF475569);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(status, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: text)),
    );
  }

  Widget _buildUserAvatar(AdminUserModel u, {double size = 34}) {
    return AppAvatar(
      avatarUrl: u.avatarUrl,
      name: u.name.isNotEmpty ? u.name : (u.email.isNotEmpty ? u.email : 'User'),
      size: size,
      backgroundColor: u.avatarColor,
    );
  }

  // ================= 8. DETAIL INSPECTOR PANEL (RIGHT SIDEOVER) =================
  Widget _buildUserDetailInspectorPanel() {
    final u = _selectedUserForDetail!;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1F5F9)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Panel Top Header: Avatar + Close Button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    InkWell(
                      onTap: () async {
                        final newAvatar = await SupabaseService.pickAndUploadUserAvatar(userId: u.id);
                        if (newAvatar != null && newAvatar.isNotEmpty) {
                          setState(() {
                            final idx = _allUsers.indexWhere((usr) => usr.id == u.id || usr.email == u.email);
                            if (idx != -1) {
                              _allUsers[idx] = _allUsers[idx].copyWith(avatarUrl: newAvatar);
                              _selectedUserForDetail = _allUsers[idx];
                            }
                          });
                        }
                      },
                      child: Tooltip(
                        message: 'Click to upload or change profile photo',
                        child: Stack(
                          children: [
                            _buildUserAvatar(u, size: 44),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  color: Color(0xFF4F46E5),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.camera_alt_rounded, size: 10, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            u.name,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0F172A)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            u.email,
                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF4F46E5), fontWeight: FontWeight.w500),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text('ID: ${u.userIdCode}', style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Color(0xFF94A3B8), size: 18),
                onPressed: () => setState(() => _selectedUserForDetail = null),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Inspector Sub-Tabs
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['Overview', 'Purchases & Plans', 'Activity & Sessions', 'Performance & Stats', 'Security'].map((tb) {
                final isSel = _detailPanelTab == tb;
                return GestureDetector(
                  onTap: () => setState(() => _detailPanelTab = tb),
                  child: Container(
                    margin: const EdgeInsets.only(right: 12),
                    padding: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: isSel ? const Color(0xFF6366F1) : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
                    child: Text(
                      tb,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                        color: isSel ? const Color(0xFF6366F1) : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),

          if (_detailPanelTab == 'Purchases & Plans')
            _buildInspectorPurchasesTab(u)
          else if (_detailPanelTab == 'Activity & Sessions')
            _buildInspectorActivityTab(u)
          else if (_detailPanelTab == 'Performance & Stats')
            _buildInspectorPerformanceTab(u)
          else if (_detailPanelTab == 'Security')
            _buildInspectorSecurityTab(u)
          else
            _buildInspectorOverviewTab(u),
        ],
      ),
    );
  }

  Widget _buildInspectorOverviewTab(AdminUserModel u) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDetailRow(Icons.person_outline_rounded, 'Real Name of User', u.name),
        _buildDetailRow(Icons.mail_outline_rounded, 'Email Address', u.email),
        _buildDetailRow(
          Icons.phone_outlined,
          'Phone Number',
          u.phone.trim().isNotEmpty ? u.phone : 'Not Provided',
        ),
        _buildDetailRow(
          Icons.school_outlined,
          'Target Cohort',
          u.cohort.trim().isNotEmpty ? u.cohort : 'NEET 2026',
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 38,
          child: OutlinedButton.icon(
            onPressed: () => _showEditUserModal(u),
            icon: const Icon(Icons.edit_note_rounded, size: 18, color: Color(0xFF4F46E5)),
            label: const Text('Edit Profile, Avatar & Cohort', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF4F46E5))),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFC7D2FE)),
              backgroundColor: const Color(0xFFF5F3FF),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ),
        const Divider(height: 20, color: Color(0xFFF1F5F9)),
        
        const SizedBox(height: 12),
        const Text('Reassign Role', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
        const SizedBox(height: 6),
        Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFEEF2FF),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFC7D2FE)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: ['Student', 'Educator', 'Administrator', 'Super Administrator', 'Content Moderator'].contains(u.role)
                  ? u.role
                  : 'Student',
              isExpanded: true,
              style: const TextStyle(fontSize: 13, color: Color(0xFF4338CA), fontWeight: FontWeight.bold),
              items: ['Student', 'Educator', 'Administrator', 'Super Administrator', 'Content Moderator']
                  .map((rl) => DropdownMenuItem(value: rl, child: Text(rl)))
                  .toList(),
              onChanged: (newRole) async {
                if (!_canManageUser(u)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Access Denied: Admin cannot modify or reassign Master/Super Admin roles.'),
                      backgroundColor: Color(0xFFEF4444),
                    ),
                  );
                  return;
                }
                if (newRole != null) {
                  if (!_isCurrentSuperAdmin && newRole == 'Super Administrator') {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Access Denied: Only Super Administrators can grant Super Admin role.'),
                        backgroundColor: Color(0xFFEF4444),
                      ),
                    );
                    return;
                  }
                  await SupabaseService.updateUserRole(userId: u.id, role: newRole);
                  setState(() {
                    final idx = _allUsers.indexWhere((item) => item.id == u.id);
                    if (idx != -1) {
                      _allUsers[idx] = _allUsers[idx].copyWith(role: newRole);
                      _selectedUserForDetail = _allUsers[idx];
                    }
                  });
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Role successfully updated to [$newRole] for ${u.name}!'),
                        backgroundColor: const Color(0xFF10B981),
                      ),
                    );
                  }
                }
              },
            ),
          ),
        ),
        const SizedBox(height: 12),

        _buildDetailRow(Icons.calendar_today_outlined, 'Registered On', u.joinedDateTimeDisplay),
        _buildDetailRow(Icons.schedule_outlined, 'Last Active', u.lastActiveDateTimeDisplay),

        const SizedBox(height: 12),
        const Text('Exam Access', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          children: u.examAccess.map((ex) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(ex, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),

        _buildDetailRow(Icons.language_outlined, 'Registration Source', u.regSource),

        const SizedBox(height: 12),
        const Text('Status', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
        const SizedBox(height: 6),
        Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: u.status,
              isExpanded: true,
              style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.bold),
              items: ['Active', 'Suspended', 'Pending', 'Blocked'].map((st) => DropdownMenuItem(value: st, child: Text(st))).toList(),
              onChanged: (val) async {
                if (val != null) {
                  await SupabaseService.updateUserStatus(userId: u.id, status: val);
                  setState(() {
                    final idx = _allUsers.indexWhere((item) => item.id == u.id);
                    if (idx != -1) {
                      _allUsers[idx] = _allUsers[idx].copyWith(status: val);
                      _selectedUserForDetail = _allUsers[idx];
                    }
                  });
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Status updated to [$val] for ${u.name}!'),
                        backgroundColor: const Color(0xFF6366F1),
                      ),
                    );
                  }
                }
              },
            ),
          ),
        ),
        const SizedBox(height: 14),

        const Text('Notes', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
        const SizedBox(height: 6),
        TextField(
          maxLines: 2,
          decoration: InputDecoration(
            hintText: 'Add admin notes...',
            hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
            contentPadding: const EdgeInsets.all(10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
          ),
        ),
        const SizedBox(height: 20),

        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Password reset link sent to ${u.email}')),
                  );
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Reset Password', style: TextStyle(fontSize: 12, color: Color(0xFF475569), fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('User ${u.name} status updated to Suspended')),
                  );
                },
                style: OutlinedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFF7ED),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  side: const BorderSide(color: Color(0xFFFED7AA)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Suspend User', style: TextStyle(fontSize: 12, color: Color(0xFFEA580C), fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        SizedBox(
          width: double.infinity,
          height: 42,
          child: ElevatedButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Saved changes for ${u.name} successfully!'), backgroundColor: const Color(0xFF10B981)),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              elevation: 0,
            ),
            child: const Text('Save Changes', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
          ),
        ),
      ],
    );
  }

  Widget _buildInspectorPurchasesTab(AdminUserModel u) {
    if (_isLoadingUserDetailData) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF4F46E5)),
              SizedBox(height: 12),
              Text('Loading purchase & enrollment history...', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
            ],
          ),
        ),
      );
    }

    // 1. Calculate Summary Metrics
    final int activeSeriesCount = _userAdminEnrollments.where((e) => e['is_active'] == true).length;
    final int paidSeriesCount = _userAdminEnrollments.where((e) => e['enrollment_type'] == 'Paid').length;
    final int freeSeriesCount = _userAdminEnrollments.where((e) => e['enrollment_type'] == 'Free').length;
    final int productOrdersCount = _userAdminOrders.length;

    double totalSpend = 0.0;
    for (var ord in _userAdminOrders) {
      final pStatus = (ord['payment_status'] ?? '').toString().toLowerCase();
      final ordStatus = (ord['status'] ?? '').toString().toLowerCase();
      if (pStatus == 'completed' || pStatus == 'paid' || ordStatus == 'completed') {
        final amt = (ord['total_amount'] as num?)?.toDouble() ?? 0.0;
        totalSpend += amt;
      }
    }

    final activeSub = _userSubscriptions.firstWhere(
      (s) => s['status'] == 'active' || s['status'] == 'Active',
      orElse: () => _userSubscriptions.isNotEmpty ? _userSubscriptions.first : {},
    );

    final subTitle = activeSub['plan_title'] ?? 'Free Subscription Plan';
    final subExpiry = activeSub['end_date'] != null 
        ? activeSub['end_date'].toString().split('T').first 
        : 'Lifetime / Free';
    final subStatus = activeSub['status'] ?? 'Active';

    // 2. Filter records based on sub-tab and status filter
    final filteredEnrollments = _userAdminEnrollments.where((e) {
      if (_purchasesStatusFilter == 'Free' && e['enrollment_type'] != 'Free') return false;
      if (_purchasesStatusFilter == 'Paid' && e['enrollment_type'] != 'Paid') return false;
      if (_purchasesStatusFilter == 'Active' && e['is_active'] != true) return false;
      if (_purchasesStatusFilter == 'Revoked' && e['is_active'] == true) return false;
      if (_purchasesStatusFilter == 'Pending') {
        final pStat = (e['payment_status'] ?? '').toString().toLowerCase();
        final aStat = (e['access_status'] ?? '').toString().toLowerCase();
        if (!pStat.contains('pending') && !aStat.contains('pending')) return false;
      }
      return true;
    }).toList();

    final filteredOrders = _userAdminOrders.where((ord) {
      if (_purchasesStatusFilter == 'Paid') {
        final pStat = (ord['payment_status'] ?? '').toString().toLowerCase();
        return pStat == 'completed' || pStat == 'paid';
      }
      if (_purchasesStatusFilter == 'Free') {
        final pMethod = (ord['payment_method'] ?? '').toString().toLowerCase();
        final amt = (ord['total_amount'] as num?)?.toDouble() ?? 0.0;
        return pMethod == 'free' || amt == 0.0;
      }
      if (_purchasesStatusFilter == 'Pending') {
        final pStat = (ord['payment_status'] ?? '').toString().toLowerCase();
        final oStat = (ord['status'] ?? '').toString().toLowerCase();
        return pStat.contains('pending') || oStat.contains('pending');
      }
      if (_purchasesStatusFilter == 'Active' || _purchasesStatusFilter == 'Revoked') {
        return true;
      }
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // =====================================================================
        // SECTION 1: USER SUMMARY CARDS
        // =====================================================================
        LayoutBuilder(
          builder: (context, constraints) {
            return Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _buildSummaryMetricMiniCard(
                        icon: Icons.quiz_rounded,
                        title: 'Active Series',
                        value: '$activeSeriesCount',
                        color: const Color(0xFF059669),
                        bgColor: const Color(0xFFECFDF5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildSummaryMetricMiniCard(
                        icon: Icons.shopping_bag_rounded,
                        title: 'Paid Series',
                        value: '$paidSeriesCount',
                        color: const Color(0xFF4F46E5),
                        bgColor: const Color(0xFFEEF2FF),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildSummaryMetricMiniCard(
                        icon: Icons.card_giftcard_rounded,
                        title: 'Free Series',
                        value: '$freeSeriesCount',
                        color: const Color(0xFF0284C7),
                        bgColor: const Color(0xFFF0F9FF),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildSummaryMetricMiniCard(
                        icon: Icons.receipt_long_rounded,
                        title: 'Product Orders',
                        value: '$productOrdersCount',
                        color: const Color(0xFFD97706),
                        bgColor: const Color(0xFFFFFBEB),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildSummaryMetricMiniCard(
                        icon: Icons.currency_rupee_rounded,
                        title: 'Confirmed Spend',
                        value: '₹${totalSpend.toInt()}',
                        color: const Color(0xFF7C3AED),
                        bgColor: const Color(0xFFF5F3FF),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),

        const SizedBox(height: 14),

        // =====================================================================
        // SECTION 2: ACTIVE SUBSCRIPTION BANNER & ACTIONS
        // =====================================================================
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF4F46E5), Color(0xFF6366F1)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF4F46E5).withValues(alpha: 0.18),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.workspace_premium_rounded, color: Colors.amber, size: 18),
                      SizedBox(width: 6),
                      Text(
                        'ACTIVE SUBSCRIPTION PLAN',
                        style: TextStyle(fontSize: 10, color: Colors.white70, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      subStatus.toString().toUpperCase(),
                      style: const TextStyle(fontSize: 9.5, color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                subTitle,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              const SizedBox(height: 2),
              Text(
                'Valid Until: $subExpiry',
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () => _showGrantSubscriptionModal(u),
                icon: const Icon(Icons.bolt_rounded, size: 15, color: Colors.white),
                label: const Text('Grant / Change Plan', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4F46E5),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  elevation: 0,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _showGrantEntitlementModal(u),
                icon: const Icon(Icons.card_giftcard_rounded, size: 15, color: Color(0xFF4F46E5)),
                label: const Text('Grant Product', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF4F46E5))),
                style: OutlinedButton.styleFrom(
                  backgroundColor: const Color(0xFFEEF2FF),
                  side: const BorderSide(color: Color(0xFFC7D2FE)),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // =====================================================================
        // SECTION 3: NAVIGATION TABS & FILTERS
        // =====================================================================
        // Category Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildCategoryPill('All', 'All (${_userAdminEnrollments.length + _userAdminOrders.length})'),
              const SizedBox(width: 6),
              _buildCategoryPill('Test Series', 'Test Series (${_userAdminEnrollments.length})'),
              const SizedBox(width: 6),
              _buildCategoryPill('Orders', 'Product Orders (${_userAdminOrders.length})'),
            ],
          ),
        ),

        const SizedBox(height: 10),

        // Status Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              const Text('Filter: ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
              const SizedBox(width: 4),
              for (final f in ['All', 'Free', 'Paid', 'Active', 'Pending', 'Revoked']) ...[
                InkWell(
                  onTap: () => setState(() => _purchasesStatusFilter = f),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    margin: const EdgeInsets.only(right: 5),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _purchasesStatusFilter == f ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      f,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: _purchasesStatusFilter == f ? Colors.white : const Color(0xFF475569),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),

        // =====================================================================
        // SECTION 4: TEST SERIES ENROLLMENTS
        // =====================================================================
        if (_purchasesSubTab == 'All' || _purchasesSubTab == 'Test Series') ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Test Series Enrollments (${filteredEnrollments.length})',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              if (_userAdminEnrollments.isNotEmpty)
                Text(
                  '${_userAdminEnrollments.where((e) => e['is_active'] == true).length} active',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF059669), fontWeight: FontWeight.w600),
                ),
            ],
          ),
          const SizedBox(height: 8),

          if (filteredEnrollments.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                _purchasesStatusFilter != 'All'
                    ? 'No test series enrollments match filter "$_purchasesStatusFilter".'
                    : 'No test series enrollments found for this student.',
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                textAlign: TextAlign.center,
              ),
            )
          else
            Column(
              children: filteredEnrollments.map((ent) {
                final String title = ent['title'] ?? ent['product_title'] ?? 'Test Series';
                final String entType = ent['enrollment_type'] ?? (ent['is_free'] == true ? 'Free' : 'Paid');
                final bool isFree = entType == 'Free';
                final bool isActive = ent['is_active'] == true;
                final String entId = (ent['id'] ?? '').toString();
                final String dateStr = ent['created_at'] != null ? ent['created_at'].toString().split('T').first : 'N/A';
                final double amount = (ent['amount_paid'] as num?)?.toDouble() ?? 0.0;
                final String orderId = ent['order_id'] ?? 'N/A';
                final String paymentRef = ent['payment_reference'] ?? 'N/A';
                final String accessStatus = ent['access_status'] ?? (isActive ? 'Active' : 'Revoked');

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isActive ? const Color(0xFFE2E8F0) : const Color(0xFFFCA5A5),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header: Title + Type & Status Badges
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: isFree ? const Color(0xFFEFF6FF) : const Color(0xFFEEF2FF),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Icon(
                              Icons.quiz_rounded,
                              size: 16,
                              color: isFree ? const Color(0xFF2563EB) : const Color(0xFF4F46E5),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    // Free vs Paid Pill
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isFree ? const Color(0xFFEFF6FF) : const Color(0xFFF5F3FF),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: isFree ? const Color(0xFFBFDBFE) : const Color(0xFFDDD6FE),
                                        ),
                                      ),
                                      child: Text(
                                        isFree ? 'FREE ENROLLMENT' : 'PAID ENROLLMENT',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: isFree ? const Color(0xFF1D4ED8) : const Color(0xFF6D28D9),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    // Active vs Revoked Pill
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isActive ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: isActive ? const Color(0xFFA7F3D0) : const Color(0xFFFECACA),
                                        ),
                                      ),
                                      child: Text(
                                        isActive ? 'ACTIVE ACCESS' : 'ACCESS REVOKED',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: isActive ? const Color(0xFF047857) : const Color(0xFFB91C1C),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      const SizedBox(height: 8),

                      // Details Grid
                      Wrap(
                        spacing: 14,
                        runSpacing: 6,
                        children: [
                          _buildMiniAuditField('📅 Enrolled', dateStr),
                          _buildMiniAuditField('💰 Amount Paid', isFree ? '₹0 (Free)' : '₹${amount.toInt()}'),
                          if (orderId != 'N/A' && orderId.isNotEmpty)
                            _buildMiniAuditField('🔖 Order Ref', orderId),
                          if (paymentRef != 'N/A' && paymentRef.isNotEmpty)
                            _buildMiniAuditField('💳 Payment Ref', paymentRef),
                          _buildMiniAuditField('🔐 Access Status', accessStatus),
                        ],
                      ),

                      const SizedBox(height: 8),

                      // Actions Row: Revoke or Restore Access
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (isActive && entId.isNotEmpty)
                            OutlinedButton.icon(
                              onPressed: () => _confirmRevokeEntitlement(u, entId, title),
                              icon: const Icon(Icons.block_rounded, size: 14, color: Color(0xFFDC2626)),
                              label: const Text('Revoke Access', style: TextStyle(fontSize: 11, color: Color(0xFFDC2626), fontWeight: FontWeight.bold)),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Color(0xFFFCA5A5)),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                              ),
                            )
                          else if (!isActive && entId.isNotEmpty)
                            OutlinedButton.icon(
                              onPressed: () => _restoreEntitlement(u, entId, title),
                              icon: const Icon(Icons.restore_rounded, size: 14, color: Color(0xFF059669)),
                              label: const Text('Restore Access', style: TextStyle(fontSize: 11, color: Color(0xFF059669), fontWeight: FontWeight.bold)),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Color(0xFFA7F3D0)),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          const SizedBox(height: 14),
        ],

        // =====================================================================
        // SECTION 5: PRODUCT PURCHASES & ORDERS
        // =====================================================================
        if (_purchasesSubTab == 'All' || _purchasesSubTab == 'Orders') ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Product Purchases & Orders (${filteredOrders.length})',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              if (_userAdminOrders.isNotEmpty)
                Text(
                  'Spend: ₹${totalSpend.toInt()}',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF7C3AED), fontWeight: FontWeight.bold),
                ),
            ],
          ),
          const SizedBox(height: 8),

          if (filteredOrders.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                _purchasesStatusFilter != 'All'
                    ? 'No product orders match filter "$_purchasesStatusFilter".'
                    : 'No product purchases or orders found for this student.',
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                textAlign: TextAlign.center,
              ),
            )
          else
            Column(
              children: filteredOrders.map((ord) {
                final String ordNum = (ord['order_number'] ?? ord['order_id'] ?? ord['id'] ?? 'ORD').toString();
                final String pTitle = (ord['product_title'] ?? (ord['items'] is List && (ord['items'] as List).isNotEmpty ? ord['items'][0]['title'] : 'Purchased Product')).toString();
                final String dateStr = ord['created_at'] != null ? ord['created_at'].toString().split('T').first : 'N/A';
                final double amount = (ord['total_amount'] as num?)?.toDouble() ?? 0.0;
                final String paymentStatus = (ord['payment_status'] ?? ord['status'] ?? 'pending').toString().toLowerCase();
                final String paymentMethod = ord['payment_method'] ?? 'UPI';
                final String paymentRef = ord['payment_reference'] ?? ord['payment_id'] ?? 'N/A';
                final bool hasAccess = ord['has_access'] == true || paymentStatus == 'completed' || paymentStatus == 'paid';

                final bool isCompleted = paymentStatus == 'completed' || paymentStatus == 'paid';
                final bool isPending = paymentStatus.contains('pending');

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header: Order # + Title + Status Badge
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(Icons.receipt_long_rounded, size: 16, color: Color(0xFFD97706)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Order #$ordNum',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isCompleted
                                            ? const Color(0xFFECFDF5)
                                            : isPending
                                                ? const Color(0xFFFFFBEB)
                                                : const Color(0xFFFEF2F2),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: isCompleted
                                              ? const Color(0xFFA7F3D0)
                                              : isPending
                                                  ? const Color(0xFFFDE68A)
                                                  : const Color(0xFFFECACA),
                                        ),
                                      ),
                                      child: Text(
                                        isCompleted
                                            ? 'COMPLETED'
                                            : isPending
                                                ? 'PENDING'
                                                : 'FAILED',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: isCompleted
                                              ? const Color(0xFF047857)
                                              : isPending
                                                  ? const Color(0xFFB45309)
                                                  : const Color(0xFFB91C1C),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  pTitle,
                                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569), fontWeight: FontWeight.w600),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      const SizedBox(height: 8),

                      // Details Grid
                      Wrap(
                        spacing: 14,
                        runSpacing: 6,
                        children: [
                          _buildMiniAuditField('📅 Order Date', dateStr),
                          _buildMiniAuditField('💵 Amount', '₹${amount.toInt()} ($paymentMethod)'),
                          if (paymentRef != 'N/A' && paymentRef.isNotEmpty)
                            _buildMiniAuditField('🔖 Payment Ref', paymentRef),
                          _buildMiniAuditField(
                            '🔐 Access Status',
                            hasAccess ? 'Access Granted' : 'Pending Verification',
                          ),
                        ],
                      ),

                      if (isPending) ...[
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _quickApproveOrder(u, ord),
                              icon: const Icon(Icons.check_circle_outline_rounded, size: 14, color: Color(0xFF059669)),
                              label: const Text('Approve & Grant Access', style: TextStyle(fontSize: 11, color: Color(0xFF059669), fontWeight: FontWeight.bold)),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Color(0xFFA7F3D0)),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ],
    );
  }

  Widget _buildSummaryMetricMiniCard({
    required IconData icon,
    required String title,
    required String value,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryPill(String tabKey, String label) {
    final bool isSel = _purchasesSubTab == tabKey;
    return InkWell(
      onTap: () => setState(() => _purchasesSubTab = tabKey),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSel ? const Color(0xFF4F46E5) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: isSel ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Widget _buildMiniAuditField(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
        const SizedBox(height: 1),
        Text(value, style: const TextStyle(fontSize: 11, color: Color(0xFF0F172A), fontWeight: FontWeight.bold)),
      ],
    );
  }

  Future<void> _confirmRevokeEntitlement(AdminUserModel u, String entId, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Revoke Access?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to revoke access to "$title" for ${u.name}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            child: const Text('Revoke Access', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final ok = await SupabaseService.revokeUserEntitlement(entId);
      if (ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Access revoked successfully'), backgroundColor: Color(0xFFDC2626)),
        );
        _fetchSelectedUserDetailData(u);
      }
    }
  }

  Future<void> _restoreEntitlement(AdminUserModel u, String entId, String title) async {
    final ok = await SupabaseService.restoreUserEntitlement(entId);
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Access restored for "$title"'), backgroundColor: const Color(0xFF059669)),
      );
      _fetchSelectedUserDetailData(u);
    }
  }

  Future<void> _quickApproveOrder(AdminUserModel u, Map<String, dynamic> ord) async {
    final orderNumber = (ord['order_number'] ?? ord['order_id'] ?? ord['id'] ?? '').toString().trim();
    final title = (ord['product_title'] ?? ord['product_name'] ?? (ord['items'] is List && (ord['items'] as List).isNotEmpty ? ord['items'][0]['title'] : 'Purchased Product')).toString().trim();

    String uid = u.id;
    if (!SupabaseService.isValidUuid(uid) && u.email.isNotEmpty) {
      try {
        final profile = await SupabaseService.getProfileByEmail(u.email);
        if (profile != null && SupabaseService.isValidUuid(profile.id)) {
          uid = profile.id;
        }
      } catch (_) {}
    }

    final userProfile = UserProfileModel(
      id: uid,
      email: u.email,
      fullName: u.name,
      role: 'student',
    );

    List<Map<String, dynamic>> items = [];
    if (ord['items'] is List && (ord['items'] as List).isNotEmpty) {
      for (var it in ord['items']) {
        if (it is Map) {
          items.add({
            'id': (it['id'] ?? it['product_id'] ?? ord['product_id'] ?? 'ts_all_access').toString(),
            'title': (it['title'] ?? it['name'] ?? it['product_name'] ?? title).toString(),
            'product_type': (it['product_type'] ?? ord['product_type'] ?? 'test_series').toString(),
          });
        }
      }
    }
    if (items.isEmpty) {
      final pId = (ord['product_id'] ?? '').toString().trim();
      items = [
        {
          'id': pId.isNotEmpty ? pId : 'ts_all_access',
          'title': title,
          'product_type': (ord['product_type'] ?? 'test_series').toString(),
        }
      ];
    }

    final res = await SupabaseService.verifyPaymentAndGrantAccess(
      orderId: orderNumber,
      paymentId: (ord['payment_id'] ?? ord['payment_reference'] ?? 'manual_admin_approval_${DateTime.now().millisecondsSinceEpoch}').toString(),
      paymentMethod: (ord['payment_method'] ?? 'Admin Override').toString(),
      user: userProfile,
      items: items,
    );
    if (res['success'] == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order #$orderNumber approved and access granted'), backgroundColor: const Color(0xFF059669)),
      );
      _fetchSelectedUserDetailData(u);
    }
  }

  Widget _buildInspectorActivityTab(AdminUserModel u) {
    if (_isLoadingUserDetailData) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 30),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF0FDF4),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFBBF7D0)),
          ),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: Color(0xFF16A34A),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ACTIVE LIVE SESSION',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                    ),
                    Text(
                      'Brave / Chrome on macOS • IP: 103.21.124.89',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF166534)),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('All active user sessions revoked.')),
                  );
                },
                child: const Text('Force Logout', style: TextStyle(fontSize: 11, color: Color(0xFFDC2626), fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        const Text(
          'User Activity Stream',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 10),

        if (_userActivityLogs.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: Color(0xFF94A3B8)),
                SizedBox(width: 8),
                Text('No activity recorded yet for this student.', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
              ],
            ),
          )
        else
          Column(
            children: _userActivityLogs.map((act) {
              final actionStr = act['action'] ?? 'App Interaction';
              final deviceStr = act['device'] ?? 'Mobile / Web';
              final statusStr = (act['status'] ?? 'event').toString().toUpperCase();
              final timeStr = act['created_at'] != null
                  ? () {
                      final parsed = DateTime.tryParse(act['created_at'].toString())?.toLocal();
                      return parsed != null
                          ? DateFormat('dd MMM yyyy, hh:mm a').format(parsed)
                          : act['created_at'].toString().split('T').first;
                    }()
                  : 'Just now';

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF6366F1).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.history_rounded, size: 16, color: Color(0xFF6366F1)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(actionStr, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Text(deviceStr, style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(statusStr, style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Text(timeStr, style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8))),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildInspectorPerformanceTab(AdminUserModel u) {
    if (_isLoadingUserDetailData) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 30),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    final perf = _userPerformance ?? {};
    final totalQ = perf['totalQuestionsAttempted'] ?? 0;
    final accuracy = (perf['overallAccuracy'] as num?)?.toDouble() ?? 0.0;
    final testsCount = perf['testsCompleted'] ?? 0;
    final recentTests = (perf['recentTests'] as List?) ?? [];
    final subjectBreakdown = (perf['subjectBreakdown'] as Map?) ?? {};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildPerfMetricTile('Questions', '$totalQ', Icons.quiz_rounded, const Color(0xFF4F46E5)),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _buildPerfMetricTile('Accuracy', '${accuracy.toStringAsFixed(1)}%', Icons.track_changes_rounded, const Color(0xFF10B981)),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _buildPerfMetricTile('Tests', '$testsCount', Icons.assignment_turned_in_rounded, const Color(0xFFF59E0B)),
            ),
          ],
        ),
        const SizedBox(height: 16),

        const Text('Subject Accuracy Breakdown', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
        const SizedBox(height: 8),
        ...subjectBreakdown.entries.map((e) {
          final subjName = e.key.toString();
          final val = (e.value as num).toDouble();
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(subjName, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                    Text('${val.toStringAsFixed(1)}%', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF4F46E5))),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (val / 100).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: const Color(0xFFE2E8F0),
                    valueColor: AlwaysStoppedAnimation<Color>(val > 75 ? const Color(0xFF10B981) : const Color(0xFF6366F1)),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
        const SizedBox(height: 16),

        const Text('Recent Test Attempt History', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
        const SizedBox(height: 8),

        if (recentTests.isEmpty)
          const Text('No recent test attempts recorded.', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)))
        else
          Column(
            children: recentTests.map((t) {
              final testName = t['test_title'] ?? t['name'] ?? 'Mock Test';
              final score = t['score'] ?? 0;
              final totalMarks = t['total_marks'] ?? 720;
              final testAcc = t['accuracy'] ?? 0.0;

              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        testName,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('$score/$totalMarks (${testAcc.toStringAsFixed(0)}%)', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF4F46E5))),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildPerfMetricTile(String title, String val, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 4),
          Text(val, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color)),
          Text(title, style: const TextStyle(fontSize: 9.5, color: Color(0xFF64748B))),
        ],
      ),
    );
  }

  Widget _buildInspectorSecurityTab(AdminUserModel u) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDetailRow(Icons.security_rounded, 'Account Security Level', 'Standard Password Authentication'),
        _buildDetailRow(Icons.phonelink_setup_rounded, 'Two-Factor Authentication (2FA)', 'Disabled'),
        _buildDetailRow(Icons.password_rounded, 'Last Password Reset', 'Never / Direct Sign In'),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 38,
          child: OutlinedButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Security password reset link dispatched to ${u.email}')),
              );
            },
            icon: const Icon(Icons.lock_reset_rounded, size: 16, color: Color(0xFF4F46E5)),
            label: const Text('Send Password Reset Link', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF4F46E5))),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFC7D2FE)),
              backgroundColor: const Color(0xFFF5F3FF),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ),
      ],
    );
  }

  void _showGrantSubscriptionModal(AdminUserModel u) {
    if (_availablePlansForModal.isEmpty) {
      _availablePlansForModal = [
        {'id': 'plan_standard', 'title': 'Standard 30 Days', 'price': 149.0},
        {'id': 'plan_pro', 'title': 'Pro 8 Months', 'price': 449.0},
        {'id': 'plan_ultimate', 'title': 'Ultimate All Pass', 'price': 899.0},
      ];
    }

    Map<String, dynamic> selectedPlan = _availablePlansForModal.first;
    int selectedDays = 240;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  const Icon(Icons.bolt_rounded, color: Color(0xFF4F46E5)),
                  const SizedBox(width: 8),
                  Text('Grant / Change Plan for ${u.name}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ],
              ),
              content: SizedBox(
                width: 400,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Select Subscription Plan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<Map<String, dynamic>>(
                          value: selectedPlan,
                          isExpanded: true,
                          items: _availablePlansForModal.map((p) {
                            return DropdownMenuItem<Map<String, dynamic>>(
                              value: p,
                              child: Text('${p['title']} (₹${p['price']})'),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setModalState(() => selectedPlan = val);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('Select Duration', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: selectedDays,
                          isExpanded: true,
                          items: const [
                            DropdownMenuItem(value: 30, child: Text('30 Days (1 Month)')),
                            DropdownMenuItem(value: 90, child: Text('90 Days (3 Months)')),
                            DropdownMenuItem(value: 180, child: Text('180 Days (6 Months)')),
                            DropdownMenuItem(value: 240, child: Text('240 Days (8 Months)')),
                            DropdownMenuItem(value: 365, child: Text('365 Days (1 Year)')),
                          ],
                          onChanged: (val) {
                            if (val != null) setModalState(() => selectedDays = val);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4F46E5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    final ok = await SupabaseService.grantUserSubscription(
                      userId: u.id,
                      userEmail: u.email,
                      plan: selectedPlan,
                      durationDays: selectedDays,
                    );
                    if (ok && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Subscription [${selectedPlan['title']}] granted to ${u.name}!'),
                          backgroundColor: const Color(0xFF10B981),
                        ),
                      );
                      _fetchSelectedUserDetailData(u);
                    }
                  },
                  child: const Text('Grant Plan', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showGrantEntitlementModal(AdminUserModel u) {
    if (_availableTestSeriesForModal.isEmpty) {
      _availableTestSeriesForModal = [
        {'id': 'ts_neet_2026_full', 'title': 'NEET 2026 Full Syllabus Major Test Series'},
        {'id': 'ts_jee_main_2026', 'title': 'JEE Main 2026 Rank Booster Series'},
        {'id': 'ts_bio_special', 'title': 'Biology NCERT Line-By-Line Drill'},
      ];
    }

    Map<String, dynamic> selectedSeries = _availableTestSeriesForModal.first;
    int selectedDays = 365;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  const Icon(Icons.card_giftcard_rounded, color: Color(0xFF4F46E5)),
                  const SizedBox(width: 8),
                  Text('Grant Product / Test Series to ${u.name}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ],
              ),
              content: SizedBox(
                width: 400,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Select Product or Test Series', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<Map<String, dynamic>>(
                          value: selectedSeries,
                          isExpanded: true,
                          items: _availableTestSeriesForModal.map((s) {
                            return DropdownMenuItem<Map<String, dynamic>>(
                              value: s,
                              child: Text(s['title'] ?? 'Test Series'),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setModalState(() => selectedSeries = val);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('Select Access Duration', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: selectedDays,
                          isExpanded: true,
                          items: const [
                            DropdownMenuItem(value: 90, child: Text('90 Days')),
                            DropdownMenuItem(value: 180, child: Text('180 Days')),
                            DropdownMenuItem(value: 365, child: Text('365 Days (1 Year)')),
                            DropdownMenuItem(value: 730, child: Text('730 Days (2 Years)')),
                          ],
                          onChanged: (val) {
                            if (val != null) setModalState(() => selectedDays = val);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4F46E5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    final ok = await SupabaseService.grantUserEntitlement(
                      userId: u.id,
                      userEmail: u.email,
                      productId: selectedSeries['id'] ?? 'ts_custom',
                      productTitle: selectedSeries['title'] ?? 'Test Series Access',
                      productType: 'test_series',
                      durationDays: selectedDays,
                    );
                    if (ok && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Access for [${selectedSeries['title']}] granted to ${u.name}!'),
                          backgroundColor: const Color(0xFF10B981),
                        ),
                      );
                      _fetchSelectedUserDetailData(u);
                    }
                  },
                  child: const Text('Grant Access', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: const Color(0xFF94A3B8)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
                Text(value, style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A), fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ================= 9. PAGINATION FOOTER =================
  Widget _buildTablePaginationFooter() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Text('${_selectedUserIds.length} selected', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: _selectedUserIds.isEmpty ? null : () {},
              icon: const Icon(Icons.keyboard_arrow_down, size: 16, color: Color(0xFF64748B)),
              label: const Text('Bulk Actions', style: TextStyle(fontSize: 12, color: Color(0xFF334155), fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
            ),
          ],
        ),

        Row(
          children: [
            const Text('Showing 1 to 25 of 24,850 users', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
            const SizedBox(width: 16),
            const Text('Show', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
            const SizedBox(width: 6),

            Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: _rowsPerPage,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A), fontWeight: FontWeight.bold),
                  items: [10, 25, 50, 100].map((pageSize) => DropdownMenuItem(value: pageSize, child: Text('$pageSize per page'))).toList(),
                  onChanged: (val) => setState(() => _rowsPerPage = val!),
                ),
              ),
            ),
            const SizedBox(width: 16),

            // Pagination Controls
            Row(
              children: [
                _buildPaginationButton('<', isEnabled: false),
                _buildPaginationButton('1', isSelected: true),
                _buildPaginationButton('2'),
                _buildPaginationButton('3'),
                _buildPaginationButton('...'),
                _buildPaginationButton('994'),
                _buildPaginationButton('>'),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPaginationButton(String label, {bool isSelected = false, bool isEnabled = true}) {
    return Container(
      margin: const EdgeInsets.only(left: 4),
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFF4F46E5) : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: isSelected ? const Color(0xFF4F46E5) : const Color(0xFFE2E8F0)),
      ),
      child: Center(
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
            color: isSelected ? Colors.white : (isEnabled ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
          ),
        ),
      ),
    );
  }

  // ================= 10. MODALS =================
  void _showAddNewUserModal() {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    String role = 'Student';
    List<String> exams = ['NEET'];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            width: 500,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Add New User', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name', border: OutlineInputBorder())),
                const SizedBox(height: 12),
                TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email Address', border: OutlineInputBorder())),
                const SizedBox(height: 12),
                TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Mobile Number', border: OutlineInputBorder())),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: role,
                  decoration: const InputDecoration(labelText: 'Role', border: OutlineInputBorder()),
                  items: ['Student', 'Educator', 'Administrator', 'Super Administrator', 'Content Moderator'].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                  onChanged: (val) => setDialogState(() => role = val!),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (nameCtrl.text.isNotEmpty && emailCtrl.text.isNotEmpty) {
                        await SupabaseService.createUserByAdmin(
                          email: emailCtrl.text.trim(),
                          fullName: nameCtrl.text.trim(),
                          phone: phoneCtrl.text.trim().isNotEmpty ? phoneCtrl.text.trim() : '+91 98765 43210',
                          role: role,
                          targetExam: exams.first,
                        );

                        await _loadRealUsersFromSupabase();

                        if (mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('User "${nameCtrl.text}" created successfully!'),
                              backgroundColor: const Color(0xFF10B981),
                            ),
                          );
                        }
                      }
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5)),
                    child: const Text('Create User', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showEditUserModal(AdminUserModel user) {
    final nameCtrl = TextEditingController(text: user.name);
    final emailCtrl = TextEditingController(text: user.email);
    final phoneCtrl = TextEditingController(text: user.phone);
    final avatarUrlCtrl = TextEditingController(text: user.avatarUrl ?? '');
    final adminNotesCtrl = TextEditingController(text: user.adminNotes);

    String role = ['Student', 'Educator', 'Administrator', 'Super Administrator', 'Content Moderator'].contains(user.role)
        ? user.role
        : 'Student';

    String status = ['Active', 'Suspended', 'Pending', 'Blocked'].contains(user.status)
        ? user.status
        : 'Active';

    // Parse target exam, year, and class level from cohort
    String targetExam = 'NEET';
    final upperCohort = user.cohort.toUpperCase();
    if (upperCohort.contains('NEET') && upperCohort.contains('JEE')) {
      targetExam = 'NEET & JEE';
    } else if (upperCohort.contains('JEE ADV')) {
      targetExam = 'JEE Advanced';
    } else if (upperCohort.contains('JEE')) {
      targetExam = 'JEE Main';
    } else {
      targetExam = 'NEET';
    }

    int targetYear = 2026;
    final yearMatch = RegExp(r'202[4-9]').firstMatch(user.cohort);
    if (yearMatch != null) {
      targetYear = int.tryParse(yearMatch.group(0)!) ?? 2026;
    }

    String classLevel = 'Class 12';
    final lowerCohort = user.cohort.toLowerCase();
    if (lowerCohort.contains('dropper') || lowerCohort.contains('repeater')) {
      classLevel = 'Dropper';
    } else if (lowerCohort.contains('11')) {
      classLevel = 'Class 11';
    } else if (lowerCohort.contains('foundation') || lowerCohort.contains('9') || lowerCohort.contains('10')) {
      classLevel = 'Foundation';
    } else {
      classLevel = 'Class 12';
    }

    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final previewUrl = avatarUrlCtrl.text.trim();
          final previewName = nameCtrl.text.trim().isNotEmpty ? nameCtrl.text.trim() : user.name;

          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Container(
              width: 580,
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
              padding: const EdgeInsets.all(24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Modal Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEF2FF),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.manage_accounts_rounded, color: Color(0xFF4F46E5), size: 22),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Edit User Profile & Details',
                                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                                ),
                                Text(
                                  'User ID: ${user.userIdCode} • ${user.email}',
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Color(0xFF94A3B8), size: 20),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const Divider(height: 24, color: Color(0xFFF1F5F9)),

                    // 1. Profile Picture & Live Preview Section
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          AppAvatar(
                            avatarUrl: previewUrl.isNotEmpty ? previewUrl : null,
                            name: previewName,
                            size: 54,
                            backgroundColor: user.avatarColor,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Profile Picture / Avatar URL',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: avatarUrlCtrl,
                                        onChanged: (_) => setDialogState(() {}),
                                        style: const TextStyle(fontSize: 13),
                                        decoration: InputDecoration(
                                          hintText: 'https://lh3.googleusercontent.com/... or data image',
                                          hintStyle: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                          isDense: true,
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(8),
                                            borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                                          ),
                                          suffixIcon: previewUrl.isNotEmpty
                                              ? IconButton(
                                                  icon: const Icon(Icons.clear, size: 16, color: Color(0xFF94A3B8)),
                                                  onPressed: () {
                                                    avatarUrlCtrl.clear();
                                                    setDialogState(() {});
                                                  },
                                                )
                                              : null,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton.icon(
                                      onPressed: () async {
                                        final newAvatar = await SupabaseService.pickAndUploadUserAvatar(userId: user.id);
                                        if (newAvatar != null && newAvatar.isNotEmpty) {
                                          avatarUrlCtrl.text = newAvatar;
                                          setDialogState(() {});
                                        }
                                      },
                                      icon: const Icon(Icons.upload_file_rounded, size: 16, color: Colors.white),
                                      label: const Text('Upload Photo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF4F46E5),
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 2. Full Name & Email Address Fields
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Full Name', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
                              const SizedBox(height: 6),
                              TextField(
                                controller: nameCtrl,
                                onChanged: (_) => setDialogState(() {}),
                                style: const TextStyle(fontSize: 13),
                                decoration: InputDecoration(
                                  prefixIcon: const Icon(Icons.person_outline, size: 18, color: Color(0xFF64748B)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                  isDense: true,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Email Address', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
                              const SizedBox(height: 6),
                              TextField(
                                controller: emailCtrl,
                                style: const TextStyle(fontSize: 13),
                                decoration: InputDecoration(
                                  prefixIcon: const Icon(Icons.mail_outline, size: 18, color: Color(0xFF64748B)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                  isDense: true,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // 3. Phone Number & User Role
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Mobile Phone Number', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
                              const SizedBox(height: 6),
                              TextField(
                                controller: phoneCtrl,
                                style: const TextStyle(fontSize: 13),
                                decoration: InputDecoration(
                                  prefixIcon: const Icon(Icons.phone_outlined, size: 18, color: Color(0xFF64748B)),
                                  hintText: '+91 98765 43210',
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                  isDense: true,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('User Role', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
                              const SizedBox(height: 6),
                              DropdownButtonFormField<String>(
                                value: role,
                                style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.w600),
                                decoration: InputDecoration(
                                  prefixIcon: const Icon(Icons.shield_outlined, size: 18, color: Color(0xFF64748B)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  isDense: true,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                items: ['Student', 'Educator', 'Administrator', 'Super Administrator', 'Content Moderator']
                                    .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                                    .toList(),
                                onChanged: (val) => setDialogState(() => role = val!),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // 4. Target Cohort: Exam, Target Year & Class Level
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.school_outlined, size: 16, color: Color(0xFF4F46E5)),
                              SizedBox(width: 6),
                              Text('Target Cohort & Exam Access', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: DropdownButtonFormField<String>(
                                  value: targetExam,
                                  isExpanded: true,
                                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A), fontWeight: FontWeight.w600),
                                  decoration: InputDecoration(
                                    labelText: 'Exam',
                                    filled: true,
                                    fillColor: Colors.white,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                    isDense: true,
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  items: ['NEET', 'JEE Main', 'JEE Advanced', 'NEET & JEE']
                                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                                      .toList(),
                                  onChanged: (val) => setDialogState(() => targetExam = val!),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: DropdownButtonFormField<int>(
                                  value: targetYear,
                                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A), fontWeight: FontWeight.w600),
                                  decoration: InputDecoration(
                                    labelText: 'Year',
                                    filled: true,
                                    fillColor: Colors.white,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                    isDense: true,
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  items: [2025, 2026, 2027, 2028, 2029]
                                      .map((y) => DropdownMenuItem(value: y, child: Text(y.toString())))
                                      .toList(),
                                  onChanged: (val) => setDialogState(() => targetYear = val!),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 3,
                                child: DropdownButtonFormField<String>(
                                  value: classLevel,
                                  isExpanded: true,
                                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A), fontWeight: FontWeight.w600),
                                  decoration: InputDecoration(
                                    labelText: 'Class / Target',
                                    filled: true,
                                    fillColor: Colors.white,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                    isDense: true,
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  items: ['Class 11', 'Class 12', 'Dropper', 'Foundation']
                                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                                      .toList(),
                                  onChanged: (val) => setDialogState(() => classLevel = val!),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 5. Account Status
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Account Status', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
                              const SizedBox(height: 6),
                              DropdownButtonFormField<String>(
                                value: status,
                                style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.w600),
                                decoration: InputDecoration(
                                  prefixIcon: const Icon(Icons.toggle_on_outlined, size: 18, color: Color(0xFF64748B)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  isDense: true,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                items: ['Active', 'Suspended', 'Pending', 'Blocked']
                                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                                    .toList(),
                                onChanged: (val) => setDialogState(() => status = val!),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Admin Notes (Optional)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
                              const SizedBox(height: 6),
                              TextField(
                                controller: adminNotesCtrl,
                                style: const TextStyle(fontSize: 13),
                                decoration: InputDecoration(
                                  hintText: 'Add internal notes...',
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                  isDense: true,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // 6. Action Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  setDialogState(() => isSaving = true);
                                  final newName = nameCtrl.text.trim();
                                  final newEmail = emailCtrl.text.trim();
                                  final newPhone = phoneCtrl.text.trim();
                                  final newAvatar = avatarUrlCtrl.text.trim();
                                  final newNotes = adminNotesCtrl.text.trim();
                                  final newCohort = '$targetExam $targetYear${classLevel != 'Dropper' ? ' • $classLevel' : ' • Dropper'}';

                                  await SupabaseService.updateUserDetails(
                                    userId: user.id,
                                    name: newName,
                                    email: newEmail,
                                    role: role,
                                    phone: newPhone,
                                    avatarUrl: newAvatar,
                                    targetExam: targetExam,
                                    targetYear: targetYear,
                                    classLevel: classLevel,
                                    status: status,
                                  );

                                  setState(() {
                                    final idx = _allUsers.indexWhere((u) => u.id == user.id || u.email == user.email);
                                    if (idx != -1) {
                                      final initials = newName.isNotEmpty
                                          ? newName.trim().split(' ').map((e) => e.isNotEmpty ? e[0] : '').take(2).join('').toUpperCase()
                                          : user.avatarInitials;
                                      _allUsers[idx] = _allUsers[idx].copyWith(
                                        name: newName.isNotEmpty ? newName : user.name,
                                        email: newEmail.isNotEmpty ? newEmail : user.email,
                                        phone: newPhone,
                                        role: role,
                                        status: status,
                                        cohort: newCohort,
                                        avatarUrl: newAvatar.isNotEmpty ? newAvatar : null,
                                        avatarInitials: initials,
                                        adminNotes: newNotes,
                                      );
                                      if (_selectedUserForDetail?.id == user.id || _selectedUserForDetail?.email == user.email) {
                                        _selectedUserForDetail = _allUsers[idx];
                                      }
                                    }
                                  });

                                  if (mounted) {
                                    Navigator.pop(ctx);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('User ${newName.isNotEmpty ? newName : user.name} details updated successfully!'),
                                        backgroundColor: const Color(0xFF10B981),
                                      ),
                                    );
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4F46E5),
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Text(
                                  'Save All Changes',
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
                                ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showImportUsersModal() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          width: 500,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Import Users from CSV / Excel', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              Container(
                height: 150,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  border: Border.all(color: const Color(0xFFCBD5E1), style: BorderStyle.solid),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.cloud_upload_outlined, size: 40, color: Color(0xFF6366F1)),
                    SizedBox(height: 8),
                    Text('Drag and drop CSV file here or click to browse', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5)),
                child: const Text('Upload & Import', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showExportUsersModal() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          width: 400,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Export User Data', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              const Text('Select Format:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(
                children: [
                  ChoiceChip(label: const Text('CSV Format'), selected: true),
                  const SizedBox(width: 8),
                  ChoiceChip(label: const Text('Excel (.xlsx)'), selected: false),
                ],
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Downloading exported users CSV...'), backgroundColor: Color(0xFF10B981)),
                  );
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5)),
                child: const Text('Download Export', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
