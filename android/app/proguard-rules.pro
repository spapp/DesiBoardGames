# Google Ads uses WorkManager, whose database and workers are created by class
# name. The release shrinker keeps the classes but drops their constructors, so
# the release app crashed as it opened (debug builds work, which hides it).
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class * extends androidx.work.InputMerger { <init>(); }
-keep class * extends androidx.work.ListenableWorker {
    <init>(android.content.Context, androidx.work.WorkerParameters);
}
