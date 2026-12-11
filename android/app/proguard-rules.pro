# SQLCipher is called from native code, so R8 must keep its classes
-keep class net.sqlcipher.** { *; }
