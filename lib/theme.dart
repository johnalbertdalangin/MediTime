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
    fontFamily:'Roboto',
    visualDensity:VisualDensity.standard,
    colorScheme:ColorScheme.fromSeed(seedColor:forest,primary:forest,surface:bg,onSurface:dark),
    appBarTheme:const AppBarTheme(backgroundColor:bg,foregroundColor:forest,elevation:0,scrolledUnderElevation:0),
    // Native Android Roboto stays crisp and works fully offline.
    // Consistent hierarchy: clear headlines, readable body, compact labels.
    textTheme:const TextTheme(
      displaySmall:TextStyle(fontSize:35,fontWeight:FontWeight.w700,
        letterSpacing:-1.1,color:forest,height:1.12),
      headlineLarge:TextStyle(fontSize:32,fontWeight:FontWeight.w700,
        letterSpacing:-.9,color:forest,height:1.16),
      headlineMedium:TextStyle(fontSize:27,fontWeight:FontWeight.w700,
        letterSpacing:-.6,color:forest,height:1.18),
      titleLarge:TextStyle(fontSize:20,fontWeight:FontWeight.w700,
        letterSpacing:-.3,color:forest,height:1.3),
      titleMedium:TextStyle(fontSize:16,fontWeight:FontWeight.w600,
        letterSpacing:-.1,color:forest,height:1.35),
      titleSmall:TextStyle(fontSize:14,fontWeight:FontWeight.w600,
        color:forest,height:1.4),
      bodyLarge:TextStyle(fontSize:16,fontWeight:FontWeight.w400,
        color:dark,height:1.5),
      bodyMedium:TextStyle(fontSize:14,fontWeight:FontWeight.w400,
        color:dark,height:1.5),
      bodySmall:TextStyle(fontSize:12.5,fontWeight:FontWeight.w400,
        color:muted,height:1.45),
      labelLarge:TextStyle(fontSize:14,fontWeight:FontWeight.w600,
        letterSpacing:0,color:forest),
      labelMedium:TextStyle(fontSize:12.5,fontWeight:FontWeight.w600,
        color:forest),
    ),
    inputDecorationTheme:InputDecorationTheme(
      filled:false,isDense:true,contentPadding:const EdgeInsets.symmetric(horizontal:13,vertical:16),
      labelStyle:const TextStyle(color:muted,fontSize:14,fontWeight:FontWeight.w500),
      floatingLabelStyle:const TextStyle(color:forest,fontSize:14,fontWeight:FontWeight.w600),
      hintStyle:const TextStyle(color:muted,fontSize:13.5),
      enabledBorder:OutlineInputBorder(borderSide:const BorderSide(color:border),borderRadius:BorderRadius.circular(11)),
      focusedBorder:OutlineInputBorder(borderSide:const BorderSide(color:forest,width:1.5),borderRadius:BorderRadius.circular(11)),
      border:OutlineInputBorder(borderSide:const BorderSide(color:border),borderRadius:BorderRadius.circular(11)),
    ),
    elevatedButtonTheme:ElevatedButtonThemeData(style:ElevatedButton.styleFrom(
      // A global infinite minimum width breaks buttons placed in Row/Column
      // without a finite horizontal constraint (for example, Record dose).
      // Full-width CTAs are explicitly sized by GreenButton instead.
      backgroundColor:forest,foregroundColor:white,elevation:2,minimumSize:const Size(0,48),
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),
      textStyle:const TextStyle(fontSize:14,fontWeight:FontWeight.w600,letterSpacing:0),
    )),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(
      textStyle: const TextStyle(fontSize:13,fontWeight:FontWeight.w600),
    )),
  );
}
