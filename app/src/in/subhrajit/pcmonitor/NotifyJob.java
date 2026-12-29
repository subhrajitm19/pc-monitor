package in.subhrajit.pcmonitor;

import android.app.Notification;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.job.JobParameters;
import android.app.job.JobService;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import org.json.JSONArray;
import org.json.JSONObject;

/** Reads the helper's event list and shows the new alerts. */
public class NotifyJob extends JobService {
    @Override public boolean onStartJob(final JobParameters params) {
        new Thread(new Runnable() {
            public void run() {
                check();
                jobFinished(params, false);
            }
        }).start();
        return true;
    }

    @Override public boolean onStopJob(JobParameters params) { return false; }

    private void check() {
        JSONObject summary = Pc.summary(this);
        if (Widget.exists(this)) Widget.show(this, summary);
        if (summary.has("problem")) return;
        SharedPreferences prefs = Pc.prefs(this);
        JSONArray events = summary.optJSONArray("events");
        if (events == null) return;
        long seen = prefs.getLong("seen", 0), newest = seen;
        for (int k = 0; k < events.length(); k++) {
            JSONObject e = events.optJSONObject(k);
            if (e == null || e.optLong("t") <= seen) continue;
            long t = e.optLong("t");
            newest = Math.max(newest, t);
            if (!"kill".equals(e.optString("level"))) show((int) (t % 100000) + k, e.optString("text"), e.optLong("a"));
        }
        prefs.edit().putLong("seen", newest).apply();
    }

    // Channels arrived in Android 8, after the SDK this app is built with, hence the reflection.
    private void show(int id, String text, long alert) {
        try {
            NotificationManager manager = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
            Notification.Builder b = new Notification.Builder(this);
            if (Build.VERSION.SDK_INT >= 26) {
                Class<?> channel = Class.forName("android.app.NotificationChannel");
                Object ch = channel.getConstructor(String.class, CharSequence.class, int.class).newInstance("pc", "PC alerts", 3);
                NotificationManager.class.getMethod("createNotificationChannel", channel).invoke(manager, ch);
                Notification.Builder.class.getMethod("setChannelId", String.class).invoke(b, "pc");
            }
            // A tap opens the alert it is about. Without the id in the data, Android would reuse one intent for all of them.
            Intent to = new Intent(this, MainActivity.class);
            if (alert > 0) to.putExtra("alert", alert).setData(android.net.Uri.parse("pcmonitor:alert/" + alert));
            PendingIntent open = PendingIntent.getActivity(this, 0, to, 0x04000000 | PendingIntent.FLAG_UPDATE_CURRENT);
            b.setSmallIcon(R.drawable.mark).setContentTitle("PC Monitor").setContentText(text)
                    .setStyle(new Notification.BigTextStyle().bigText(text)).setContentIntent(open).setAutoCancel(true);
            manager.notify(id, b.build());
        } catch (Exception e) {
            android.util.Log.w("PCMonitor", "Could not notify", e);
        }
    }
}
