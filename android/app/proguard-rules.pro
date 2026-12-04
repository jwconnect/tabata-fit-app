# AGP 9 의 R8 이 WorkManager(Room) 가 리플렉션으로 만드는 WorkDatabase_Impl 을 지워
# 릴리스 빌드가 실행 즉시 죽었다(InitializationProvider -> WorkDatabase 생성 실패).
-keep class * extends androidx.room.RoomDatabase { <init>(); }
