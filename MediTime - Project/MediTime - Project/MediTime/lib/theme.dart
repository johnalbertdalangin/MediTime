import 'package:flutter/material.dart';

abstract final class MT {
  // MediTime original forest green and warm neutral palette.
  static const bg=Color(0xFFF6F4ED);
  static const forest=Color(0xFF234F40);
  static const dark=Color(0xFF162D23);
  static const sage=Color(0xFFE6EBE2);
  static const mint=Color(0xFFDBEBE1);
  static const muted=Color(0xFF66796D);
  static const border=Color(0xFFC8D8CC);
  static const peach=Color(0xFFF8DAB8);
  static const orange=Color(0xFFF2A559);
  static const white=Color(0xFFFFFFFF);
  static ThemeData get theme => ThemeData(
    useMaterial3:true,scaffoldBackgroundColor:bg,
    colorScheme:ColorScheme.fromSeed(seedColor:forest,primary:forest,surface:bg,onSurface:dark),
    appBarTheme:const AppBarTheme(backgroundColor:bg,foregroundColor:forest,elevation:0,scrolledUnderElevation:0),
    textTheme:const TextTheme(
      headlineLarge:TextStyle(fontSize:33,fontWeight:FontWeight.w800,letterSpacing:-1.0,color:forest,height:1.09),
      headlineMedium:TextStyle(fontSize:29,fontWeight:FontWeight.w800,letterSpacing:-.8,color:forest,height:1.13),
      titleLarge:TextStyle(fontSize:21,fontWeight:FontWeight.w700,color:forest),
      titleMedium:TextStyle(fontSize:16,fontWeight:FontWeight.w700,color:forest),
      bodyMedium:TextStyle(fontSize:14,color:dark),
      bodySmall:TextStyle(fontSize:12,color:muted),
    ),
    inputDecorationTheme:InputDecorationTheme(
      filled:false,isDense:true,contentPadding:const EdgeInsets.symmetric(horizontal:13,vertical:16),
      hintStyle:const TextStyle(color:muted,fontSize:13),
      enabledBorder:OutlineInputBorder(borderSide:const BorderSide(color:border),borderRadius:BorderRadius.circular(11)),
      focusedBorder:OutlineInputBorder(borderSide:const BorderSide(color:forest,width:1.5),borderRadius:BorderRadius.circular(11)),
      border:OutlineInputBorder(borderSide:const BorderSide(color:border),borderRadius:BorderRadius.circular(11)),
    ),
    elevatedButtonTheme:ElevatedButtonThemeData(style:ElevatedButton.styleFrom(
      // A global infinite minimum width breaks buttons placed in Row/Column
      // without a finite horizontal constraint (for example, Record dose).
      // Full-width CTAs are explicitly sized by GreenButton instead.
      backgroundColor:forest,foregroundColor:white,elevation:2,minimumSize:const Size(0,48),
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),textStyle:const TextStyle(fontSize:14,fontWeight:FontWeight.w700),
    )),
  );
}
