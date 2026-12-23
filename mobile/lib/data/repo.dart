import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart' show ValueNotifier;
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';
import '../l10n.dart' show isAr;

SupabaseClient get db => Supabase.instance.client;

typedef Json = Map<String, dynamic>;

num n(dynamic v) => v is num ? v : num.tryParse('${v ?? 0}') ?? 0;

/// All database access for the app lives here (one place to change queries).
class Repo {
  /// Bumped after every successful change (stock, waste, donation, discount…).
  /// Screens that show numbers listen to it and reload, so the dashboard is always up to date.
  static final changes = ValueNotifier<int>(0);
  static Timer? _debounce;
  /// Several changes in a row (e.g. waste + stock update) cause a single refresh of the screens.
  static void changed() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () => changes.value++);
  }

  // ---------------- auth / profile ----------------
  static String? get uid => db.auth.currentUser?.id;

  /// Set when the profile loads; screens that show "all organizations" only do so for the admin.
  static bool isAdminCached = false;

  static Future<Json?> myProfile() async {
    if (uid == null) return null;
    final p = await db.from('app_user').select('*, role(name)').eq('user_id', uid!).maybeSingle();
    isAdminCached = roleOf(p) == 'admin';
    return p;
  }

  static String roleOf(Json? profile) => (profile?['role'] as Map?)?['name'] as String? ?? 'food_provider';

  static Future<void> signIn(String email, String password) =>
      db.auth.signInWithPassword(email: email.trim(), password: password);

  /// Returns true if the user is signed in right away (email confirmation disabled).
  static Future<bool> signUp({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String role,
    String? phone,
    String? orgName,
  }) async {
    // phone and charity name travel in the metadata: the database trigger creates them
    // (with email confirmation on there is no session yet, so the app cannot insert them itself)
    final res = await db.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: appUrl,
      data: {
        'first_name': firstName.trim(),
        'last_name': lastName.trim(),
        'role': role,
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        if (orgName != null && orgName.trim().isNotEmpty) 'org_name': orgName.trim(),
      },
    );
    // Supabase returns a user without identities when the email is already registered (and confirmed)
    if (res.user != null && (res.user!.identities?.isEmpty ?? false)) {
      throw const AuthException('User already registered');
    }
    return res.session != null;
  }

  static Future<void> resendConfirmation(String email) =>
      db.auth.resend(type: OtpType.signup, email: email.trim(), emailRedirectTo: appUrl);

  static Future<void> resetPassword(String email) => db.auth.resetPasswordForEmail(email.trim(), redirectTo: appUrl);

  static Future<void> setNewPassword(String password) => db.auth.updateUser(UserAttributes(password: password));
  static Future<void> signOut() => db.auth.signOut();

  // ---------------- organizations / branches ----------------
  /// Branches this account works in: the admin sees all, an owner sees its organizations' branches,
  /// a staff member sees the branch it was added to.
  static Future<List<Json>> branches({bool all = false}) async {
    if (all) return db.from('branch').select('*, organization(name, type)').order('branch_id');
    final owned = await db.from('branch').select('*, organization!inner(name, type, owner_id)').eq('organization.owner_id', uid!).order('branch_id');
    final staffAt = await db.from('staff').select('branch_id').eq('user_id', uid!);
    final ids = {for (final b in owned) b['branch_id']};
    final extra = staffAt.map((s) => s['branch_id']).where((id) => !ids.contains(id)).toList();
    final more = extra.isEmpty ? <Json>[] : await db.from('branch').select('*, organization(name, type)').inFilter('branch_id', extra);
    return [...owned, ...more];
  }

  /// First-time setup of a food provider: organization + first branch (database function setup_organization).
  static Future<int> setupOrganization({required String name, required String type, required String branch, required String city, String? street, String? phone}) async {
    final id = await db.rpc('setup_organization', params: {
      'p_org_name': name, 'p_type': type, 'p_branch_name': branch, 'p_city': city, 'p_street': street, 'p_phone': phone,
    });
    changed();
    return (id as num).toInt();
  }

  static Future<List<String>> cities() async =>
      [for (final r in await db.from('city_location').select('name').order('name')) '${r['name']}'];

  static Future<List<Json>> organizations({bool all = false}) {
    final q = db.from('organization').select('*, branch(branch_id, name, status)');
    return (all ? q : q.eq('owner_id', uid!)).order('org_id');
  }

  static Future<List<Json>> staff(int branchId) =>
      db.from('staff').select().eq('branch_id', branchId).order('staff_id');

  static Future<void> addStaff(Json data) => db.from('staff').insert(data);
  static Future<void> updateStaff(int id, Json data) => db.from('staff').update(data).eq('staff_id', id);

  // ---------------- dashboard ----------------
  static Future<Json> kpis() async => (await db.from('v_kpis').select().single());

  static Future<List<Json>> wasteByMonth(int branchId) =>
      db.from('v_waste_by_branch_month').select().eq('branch_id', branchId).order('month');

  static Future<List<Json>> wasteByCategory() => db.from('v_waste_by_category').select();

  static Future<List<Json>> rescueImpact() => db.from('v_rescue_impact').select().order('month');

  static Future<List<Json>> wasteSpikes() => db.rpc('detect_waste_spikes').then((v) => List<Json>.from(v as List));

  // ---------------- inventory ----------------
  static Future<List<Json>> inventory(int branchId, {bool onlyInStock = true}) {
    var q = db.from('v_inventory_status').select().eq('branch_id', branchId);
    if (onlyInStock) q = q.gt('quantity', 0).gte('expiry_date', DateTime.now().subtract(const Duration(days: 3)).toIso8601String().substring(0, 10));
    return q.order('expiry_date').limit(200);
  }

  static List<Json>? _foodItems;
  /// The food item catalogue changes rarely, so it is loaded once per session.
  static Future<List<Json>> foodItems() async =>
      _foodItems ??= await db.from('food_item').select('*, food_category(name)').order('name');

  static Future<void> addInventory(Json data) async {
    await db.from('inventory').insert(data);
    changed();
  }

  /// Live AI predictions per batch (database view v_inventory_ai: forecaster -> waste-risk classifier)
  static Future<Map<int, Json>> inventoryAi(int branchId) async {
    final rows = await db.from('v_inventory_ai').select().eq('branch_id', branchId);
    return {for (final r in rows) r['inventory_id'] as int: r};
  }

  static Future<int> refreshForecasts() async => n(await db.rpc('refresh_forecasts', params: {'p_days': 7})).toInt();

  /// Correct the counted quantity of a batch (stock take).
  static Future<void> setInventoryQuantity(int id, num qty) async {
    await db.from('inventory').update({'quantity': qty}).eq('inventory_id', id);
    changed();
  }

  static Future<bool> batchExists(int branchId, String batch) async =>
      (await db.from('inventory').select('inventory_id').eq('branch_id', branchId).eq('batch_number', batch.trim()).limit(1)).isNotEmpty;

  // ---------------- waste ----------------
  static Future<void> recordWaste(Json data) async {
    await db.from('waste_record').insert(data);
    changed();
  }

  static Future<List<Json>> wasteRecords(int branchId, DateTime from) => db
      .from('waste_record')
      .select('*, inventory!inner(branch_id, batch_number, unit, food_item(name, food_category(name)))')
      .eq('inventory.branch_id', branchId)
      .gte('waste_date', from.toIso8601String().substring(0, 10))
      .order('waste_date', ascending: false);

  static Future<List<Json>> recentWaste(int branchId) => db
      .from('waste_record')
      .select('*, inventory!inner(branch_id, batch_number, unit, food_item(name, food_category(name)))')
      .eq('inventory.branch_id', branchId)
      .order('waste_date', ascending: false)
      .limit(50);

  // ---------------- forecasting ----------------
  static Future<List<Json>> forecasts(int branchId) => db
      .from('demand_forecast')
      .select('*, food_item(name, unit, food_category(name))')
      .eq('branch_id', branchId)
      .gte('forecast_date', DateTime.now().subtract(const Duration(days: 7)).toIso8601String().substring(0, 10))
      .order('forecast_date');

  // ---------------- discounts ----------------
  static Future<int> suggestDiscounts() async => n(await db.rpc('suggest_discounts')).toInt();

  static Future<List<Json>> discounts(int branchId) => db
      .from('price_discount')
      .select('*, inventory!inner(branch_id, batch_number, quantity, unit, expiry_date, food_item(name))')
      .eq('inventory.branch_id', branchId)
      .inFilter('status', ['suggested', 'approved'])
      .order('end_date');

  /// Start a discount on one batch straight from the inventory card.
  static Future<void> createDiscount({required int inventoryId, required num percentage, required num price, required String endDate, String status = 'approved'}) async {
    await db.from('price_discount').insert({
      'inventory_id': inventoryId, 'percentage': percentage, 'original_price': price, 'end_date': endDate, 'status': status,
    });
    changed();
  }

  static Future<void> setDiscountPercentage(int id, num percentage) async {
    await db.from('price_discount').update({'percentage': percentage}).eq('discount_id', id);
    changed();
  }

  static Future<void> setDiscountStatus(int id, String status) async {
    await db.from('price_discount').update({'status': status}).eq('discount_id', id);
    changed();
  }

  // ---------------- donations ----------------
  static const _donationSelect =
      '*, branch(name, street, city), donation_item(quantity, unit, inventory(food_item(name, food_category(name)))), '
      'donation_allocation(allocation_id, allocation_date, status, quantity, match_score, charity_profile(name, city), '
      'delivery(delivery_id, status, driver_name, tracking_number, pickup_time, delivery_time, food_safety_check(check_time, compliance_status, temperature_c)))';

  /// One donation with everything needed to draw its tracking timeline.
  static Future<Json?> donationById(int id) => db.from('donation').select(_donationSelect).eq('donation_id', id).maybeSingle();

  static Future<List<Json>> donations(int branchId) =>
      db.from('donation').select(_donationSelect).eq('branch_id', branchId).order('donation_date', ascending: false).limit(60);

  static Future<int> createDonation({
    required int branchId,
    required DateTime deadline,
    String? notes,
    required List<Json> items,
  }) async {
    final d = await db
        .from('donation')
        .insert({'branch_id': branchId, 'pickup_deadline': deadline.toUtc().toIso8601String(), 'notes': notes})
        .select('donation_id')
        .single();
    final id = d['donation_id'] as int;
    try {
      await db.from('donation_item').insert(items.map((e) => {...e, 'donation_id': id}).toList());
    } catch (_) {
      // an item was refused (expired, not enough stock…): don't leave an empty donation behind
      await db.from('donation').delete().eq('donation_id', id);
      rethrow;
    }
    changed();
    return id;
  }

  static Future<List<Json>> matchCharities(int donationId) =>
      db.rpc('match_charities', params: {'p_donation_id': donationId}).then((v) => List<Json>.from(v as List));

  static Future<void> allocate({required int donationId, required int charityId, required num quantity, num? score}) async {
    await db.from('donation_allocation').insert({
      'donation_id': donationId,
      'charity_id': charityId,
      'quantity': quantity,
      'match_score': score,
      'status': 'proposed',
    });
    changed();
  }

  static Future<List<Json>> charities() => db.from('charity_profile').select().order('name');

  // ---------------- charity side ----------------
  static Future<Json?> myCharity() =>
      db.from('charity_profile').select().eq('user_id', uid!).maybeSingle();

  static Future<List<Json>> allocationsFor(int charityId) => db
      .from('donation_allocation')
      .select('*, donation(donation_date, pickup_deadline, notes, branch(name, street, city), '
          'donation_item(quantity, unit, inventory(food_item(name, food_category(name))))), delivery(status, driver_name, tracking_number)')
      .eq('charity_id', charityId)
      .order('allocation_date', ascending: false);

  static Future<void> respondAllocation(int allocationId, String status) async {
    final rows = await db.from('donation_allocation').update({'status': status}).eq('allocation_id', allocationId).select('allocation_id');
    // Row Level Security silently skips the update when the charity is not verified / active yet
    if ((rows as List).isEmpty) throw Exception('NOT_VERIFIED');
    changed();
  }

  static Future<void> updateCharity(int id, Json data) => db.from('charity_profile').update(data).eq('charity_id', id);

  // ---------------- driver side ----------------
  static const _deliverySelect =
      '*, donation_allocation(quantity, charity_profile(name, street, city, latitude, longitude), '
      'donation(donation_id, pickup_deadline, branch(name, street, city, latitude, longitude), '
      'donation_item(quantity, unit, inventory(food_item(name, food_category(name))))))';

  static Future<List<Json>> openDeliveries() => db
      .from('delivery')
      .select(_deliverySelect)
      .isFilter('driver_id', null)
      .eq('status', 'scheduled')
      .order('delivery_id', ascending: false);

  static Future<List<Json>> myDeliveries() =>
      db.from('delivery').select(_deliverySelect).eq('driver_id', uid!).order('delivery_id', ascending: false);

  static Future<List<Json>> allDeliveries() =>
      db.from('delivery').select(_deliverySelect).order('delivery_id', ascending: false).limit(60);

  static Future<void> claimDelivery(int id, Json profile, {String vehicle = 'refrigerated_van'}) =>
      db.from('delivery').update({
        'driver_id': uid,
        'driver_name': '${profile['first_name']} ${profile['last_name']}',
        'vehicle_type': vehicle,
      }).eq('delivery_id', id);

  static Future<void> setDeliveryStatus(int id, String status) =>
      db.from('delivery').update({'status': status}).eq('delivery_id', id);

  static Future<void> addSafetyCheck(Json data) => db.from('food_safety_check').insert({...data, 'checked_by': uid});

  static Future<List<Json>> safetyChecks(int deliveryId) =>
      db.from('food_safety_check').select().eq('delivery_id', deliveryId).order('check_time');

  // ---------------- "Ask the Chef" recipes ----------------
  static Future<List<Json>> suggestRecipes(List<String> have, {int limit = 6, int? maxMinutes, String? tag}) => db
      // in Arabic only the translated recipes are suggested, with Arabic names and ingredients
      .rpc('suggest_recipes', params: {'p_have': have, 'p_limit': limit, 'p_max_minutes': maxMinutes, 'p_tag': tag, 'p_halal': true, 'p_arabic': isAr})
      .then((v) => List<Json>.from(v as List));

  static Future<Json?> recipe(int id) => db.from('recipe').select().eq('recipe_id', id).maybeSingle();

  static Future<List<String>> expiringItemNames() async {
    final rows = await db
        .from('v_inventory_status')
        .select('food_item')
        .inFilter('expiry_alert', ['critical', 'warning'])
        .gt('quantity', 0)
        .limit(60);
    return rows.map((r) => r['food_item'] as String).toSet().toList();
  }

  // ---------------- notifications / profile ----------------
  static Future<List<Json>> notifications() =>
      db.from('notification').select().eq('user_id', uid!).order('created_at', ascending: false).limit(50);

  static Future<void> markRead(int id) async {
    await db.from('notification').update({'is_read': true}).eq('notification_id', id);
    changed();
  }

  static Future<void> markAllRead() async {
    await db.from('notification').update({'is_read': true}).eq('user_id', uid!).eq('is_read', false);
    changed();
  }

  static Future<int> unreadCount() async {
    if (uid == null) return 0;
    final r = await db.from('notification').select('notification_id').eq('user_id', uid!).eq('is_read', false);
    return (r as List).length;
  }

  // ---------------- dashboard ----------------
  /// Everything the home dashboard shows for one branch and period (1, 7 or 30 days) – one call.
  static Future<Json> dashboard(int branchId, int days) async =>
      Json.from(await db.rpc('dashboard_summary', params: {'p_branch': branchId, 'p_days': days}) as Map);

  /// 7-day demand forecast from the deployed model, using the real weather forecast and approved discounts.
  static Future<Json> forecastWeek(int branchId, List<String>? weather) async =>
      Json.from(await db.rpc('forecast_week', params: {'p_branch': branchId, 'p_weather': weather}) as Map);

  /// Free 7-day weather forecast (Open-Meteo, no key) mapped to the model's weather values.
  /// Returns null when offline – the forecast then assumes a normal sunny day.
  static Future<List<Json>?> weather(num? lat, num? lng) async {
    if (lat == null || lng == null) return null;
    try {
      final r = await http
          .get(Uri.parse('https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lng'
              '&daily=weathercode,temperature_2m_max&timezone=Africa%2FCairo&forecast_days=7'))
          .timeout(const Duration(seconds: 6));
      final d = (jsonDecode(r.body) as Map)['daily'] as Map;
      final codes = List.from(d['weathercode']), temps = List.from(d['temperature_2m_max']);
      return [
        for (var i = 0; i < codes.length; i++)
          {
            'date': d['time'][i],
            'temp': n(temps[i]),
            'weather': n(temps[i]) >= 32
                ? 'Hot'
                : (n(codes[i]) >= 51 ? 'Rainy' : (n(codes[i]) >= 2 ? 'Cloudy' : 'Sunny')),
          }
      ];
    } catch (_) {
      return null;
    }
  }

  static Future<void> updateProfile(Json data) => db.from('app_user').update(data).eq('user_id', uid!);

  static Future<List<Json>> myPhones() => db.from('user_phone_number').select().eq('user_id', uid!);

  static Future<void> setPhone(String phone) async {
    await db.from('user_phone_number').delete().eq('user_id', uid!);
    if (phone.trim().isNotEmpty) await db.from('user_phone_number').insert({'user_id': uid, 'phone_number': phone.trim()});
  }
}
