# WorkManager (background backup) builds its database by reflection; keep
# the constructors the release shrinker would otherwise remove.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
