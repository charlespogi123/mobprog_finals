import 'package:flutter/material.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/login_screen.dart';



Future<void> main() async {

  WidgetsFlutterBinding.ensureInitialized();



  await Supabase.initialize(

    url: 'https://lwfqspzxqcpfglzsbrwq.supabase.co',

    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imx3ZnFzcHp4cWNwZmdsenNicndxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzA4MTU0MTgsImV4cCI6MjA4NjM5MTQxOH0.o18o8VZvKLz2xDc-jtEWONUNBZf5KpTjJ0wVQLUSftg',

  );



  runApp(const MyApp());

}



class MyApp extends StatelessWidget {

  const MyApp({super.key});



  @override

  Widget build(BuildContext context) {

    return MaterialApp(

      debugShowCheckedModeBanner: false,

      title: 'Charles App',

      theme: ThemeData(

        fontFamily: 'Montserrat',

        scaffoldBackgroundColor: const Color(0xFF222222),

        appBarTheme: const AppBarTheme(

          backgroundColor: Color(0xFF181818),

          elevation: 10,

        ),

      ),

      home: const LoginScreen(),

    );

  }

}