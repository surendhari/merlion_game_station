import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:merlion_game_station/colors.dart';
import 'package:merlion_game_station/console.dart';
import 'package:merlion_game_station/createaccount.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const MainApp());
}

bool _obscurePassword = true;

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: const SplashScreen(),
    );
  }
}

// 🔹 SplashScreen
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkLogin();
    });
  }

  Future<void> _checkLogin() async {
    final prefs = await SharedPreferences.getInstance();
    bool isLoggedIn = prefs.getBool("isLoggedIn") ?? false;

    await Future.delayed(const Duration(seconds: 1));

    if (!mounted) return;

    if (isLoggedIn) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const ConsolePage()),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 200,
              width: 200,
              child: Image.asset('assets/images/transparentlogo.png'),
            ),
            const SizedBox(height: 20),
            const Text(
              "Welcome to",
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w400,
                color: Colors.white,
              ),
            ),
            const Text(
              "Merlion Game Station",
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: AppColors.red,
              ),
            ),
            const SizedBox(height: 30),
            const CircularProgressIndicator(color: AppColors.red),
          ],
        ),
      ),
    );
  }
}

// ------------------- LOGIN PAGE -------------------
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _mobileController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isLoading = false;

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    String mobile = _mobileController.text.trim();
    String password = _passwordController.text.trim();

    setState(() => _isLoading = true);

    try {
      var response = await http.post(
        Uri.parse("https://www.merliontek.com/demo_gamecenter/api/login"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"mobile_no": mobile, "password": password}),
      );

      var data = jsonDecode(response.body);
      print("Login Response: $data");

      if (response.statusCode == 200 && data["status"] == true) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool("isLoggedIn", true);

        var user = data["user"] ?? {};
        await prefs.setString("fullname", user["fullname"]?.toString() ?? "");
        await prefs.setString("age", user["age"]?.toString() ?? "");
        await prefs.setString("mobile_no", user["mobile_no"]?.toString() ?? "");
        await prefs.setString("location", user["location"]?.toString() ?? "");
        await prefs.setString("pincode", user["pincode"]?.toString() ?? "");
        await prefs.setString("profile_image", user["profile_image"]?.toString() ?? "");

        if (!mounted) return;
        _mobileController.clear();
        _passwordController.clear();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              "🧭 You’re In! Login Successful 🔓",
              style: TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.w600),
            ),
            backgroundColor: Colors.green[800],
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
              side: const BorderSide(color: Colors.white24, width: 1),
            ),
            elevation: 6,
            duration: const Duration(seconds: 3),
          ),
        );

        Navigator.of(context, rootNavigator: true).pushReplacement(
          MaterialPageRoute(builder: (context) => const ConsolePage()),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              "😬 Incorrect mobile number / password ❌ ",
              style: TextStyle(fontSize: 15, color: Colors.white, fontWeight: FontWeight.w600),
            ),
            backgroundColor: const Color.fromARGB(230, 175, 70, 70),
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
              side: const BorderSide(color: Colors.white24, width: 1),
            ),
            elevation: 6,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      filled: true,
      fillColor: AppColors.textbox,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(7),
        borderSide: BorderSide(color: AppColors.white),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(7),
        borderSide: BorderSide(color: AppColors.white, width: 0.5),
      ),
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 14, color: Colors.white30),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.all(25),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  const Text(
                    "Login",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 250,
                    width: 250,
                    child: Image.asset('assets/images/transparentlogo.png'),
                  ),
                  const Text(
                    "Book your gaming sessions",
                    style: TextStyle(
                      color: Color.fromARGB(255, 246, 244, 244),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 40),

                  // Mobile Field
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Mobile Number",
                      style: TextStyle(color: AppColors.white, fontSize: 14),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _mobileController,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                    validator: (value) {
                      if (value == null || value.isEmpty) return "Please enter your mobile number";
                      if (value.length != 10) return "Mobile number must be 10 digits";
                      return null;
                    },
                    decoration: _inputDecoration("Enter Your Mobile Number"),
                    style: TextStyle(color: AppColors.white),
                  ),

                  const SizedBox(height: 18),

                  // Password Field (✅ simplified)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Password",
                      style: TextStyle(color: AppColors.white, fontSize: 14),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    keyboardType: TextInputType.text,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return "Please enter your password";
                      }
                      if (value.length < 6) {
                        return "Password must be at least 6 characters";
                      }
                      return null;
                    },
                    decoration: _inputDecoration("Enter Your Password").copyWith(
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword ? Icons.visibility_off : Icons.visibility,
                          color: Colors.white70,
                        ),
                        onPressed: () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                      ),
                    ),
                    style: TextStyle(color: AppColors.white),
                  ),

                  const SizedBox(height: 20),

                  SizedBox(
                    height: 38,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _login,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.red,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 150),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              "Login",
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                    ),
                  ),

                  const SizedBox(height: 30),
                  const Divider(color: Colors.white60),
                  const Text(
                    "Don't have an account?",
                    style: TextStyle(color: AppColors.white, fontSize: 15),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 34,
                    child: ElevatedButton(
                      onPressed: () {
                        _mobileController.clear();
                        _passwordController.clear();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const Createaccount(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(horizontal: 100),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                        side: BorderSide(color: AppColors.white, width: 0.5),
                      ),
                      child: Text(
                        "Create Account",
                        style: TextStyle(color: AppColors.red, fontSize: 16),
                      ),
                    ),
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
