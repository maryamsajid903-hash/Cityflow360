# Supabase Integration Guide

## Setup Complete! 🎉

Your Flutter project is now configured to connect with Supabase. Here's what was done:

### Files Created/Modified:

1. **`.env`** - Stores your Supabase credentials (⚠️ **NEVER commit this to git**)
2. **`lib/config/supabase_config.dart`** - Initializes Supabase
3. **`lib/services/supabase_service.dart`** - Service class with common database operations
4. **`pubspec.yaml`** - Added dependencies:
   - `supabase_flutter: ^2.6.0`
   - `dotenv: ^4.1.0`
5. **`main.dart`** - Updated to initialize Supabase on app startup

---

## ⚠️ SECURITY STEPS - DO THIS NOW:

### 1. Update `.gitignore` to exclude credentials:
Add these lines to your `.gitignore` file in the project root:
```
.env
.env.local
.env.*.local
```

### 2. Rotate Your Credentials:
Since your keys were exposed, go to your Supabase dashboard:
1. Navigate to Settings → API
2. Generate new anon key
3. Update the `.env` file

---

## How to Use Supabase in Your App

### Example 1: Fetch Data from a Table
```dart
import 'package:my_web_city/services/supabase_service.dart';

final data = await SupabaseService.getTableData('users');
print(data);
```

### Example 2: Insert Data
```dart
await SupabaseService.insertData('users', {
  'name': 'Ahmed',
  'email': 'ahmed@example.com',
});
```

### Example 3: Update Data
```dart
await SupabaseService.updateData('users', 1, {
  'name': 'Ahmed Updated',
});
```

### Example 4: Delete Data
```dart
await SupabaseService.deleteData('users', 1);
```

### Example 5: User Authentication
```dart
// Sign up
await SupabaseService.signUp('user@email.com', 'password');

// Sign in
await SupabaseService.signIn('user@email.com', 'password');

// Get current user
final user = SupabaseService.getCurrentUser();

// Sign out
await SupabaseService.signOut();
```

---

## Next Steps:

1. Run `flutter pub get` to install dependencies
2. Create tables in your Supabase dashboard
3. Update `SupabaseService` with your specific table names and operations
4. Use the service in your Flutter widgets

---

## Useful Links:
- [Supabase Docs](https://supabase.com/docs)
- [Supabase Flutter Package](https://pub.dev/packages/supabase_flutter)
- [Supabase Dashboard](https://app.supabase.com)

