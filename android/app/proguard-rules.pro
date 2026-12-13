# O AdMob (play-services-ads) traz o WorkManager 2.7 com o Room 2.2.5, cuja
# regra "-keep class * extends RoomDatabase" não mantém o construtor no modo
# completo do R8. Sem ele, o WorkManager não cria o banco e o app fecha ao
# abrir (só no release). Mantém os construtores dos bancos do Room.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
